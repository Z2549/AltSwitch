import AppKit
import SwiftUI
import AltSwitchCore

/// Orchestrates the switcher session: hotkey, selection, keyboard/mouse input, and commit/cancel.
final class SwitcherController {
    private let windowManager: WindowManager
    private let configStore: ConfigStore
    private let viewModel = SwitcherViewModel()

    private var panel: SwitcherPanel?
    private var hostingView: NSHostingView<SwitcherView>?
    private var resignObserver: NSObjectProtocol?

    private var isOpen = false
    private var isSwipeSession = false
    private var swipeBaseIndex = 0
    private var windows: [ManagedWindow] = []
    private var selectedIndex = 0
    private var modifierTimer: Timer?
    private var sawRequiredModifier = false
    private var modifierMonitorStart: TimeInterval = 0
    private var scrollAccumulator: CGFloat = 0
    private var ignoreHoverUntil = Date.distantPast

    private var thumbnailTask: Task<Void, Never>?
    private var thumbnailSessionToken = 0
    private var didWarnScreenRecording = false
    private var didLogThumbnailFailure = false
    private static let thumbnailRefreshInterval: UInt64 = 600_000_000

    init(windowManager: WindowManager, configStore: ConfigStore) {
        self.windowManager = windowManager
        self.configStore = configStore
    }

    deinit {
        thumbnailTask?.cancel()
        stopModifierTimer()
        if let resignObserver {
            NotificationCenter.default.removeObserver(resignObserver)
        }
    }

    // MARK: - Entry points

    /// Called by the Carbon hotkey. First press opens, subsequent presses cycle forward.
    func handleHotkeyPressed() {
        if isOpen {
            cycle(by: 1)
        } else {
            open(waitForModifierRelease: true)
        }
    }

    /// Called by the `openSwitcher` gesture action, where no modifier is held.
    func openFromGesture() {
        guard !isOpen else { return }
        open(waitForModifierRelease: false)
    }

    /// Used by the `--self-test` diagnostic to dismiss the panel.
    func cancelForDiagnostics() {
        cancel()
    }

    var thumbnailCountForDiagnostics: Int {
        viewModel.thumbnails.count
    }

    // MARK: - Follow-the-fingers swipe switcher

    /// Fired when horizontal finger travel passed the activation threshold.
    func handleSwipeBegan(binding: GestureBinding) {
        guard !isOpen else { return }
        open(waitForModifierRelease: false, swipeSession: true)
    }

    /// Fired whenever horizontal finger travel crosses another selection step.
    func handleSwipeStep(_ steps: Int) {
        guard isOpen, isSwipeSession else { return }
        applySwipeSteps(steps)
    }

    /// Fired when every finger lifted; commit whatever is highlighted now.
    func handleSwipeEnded(_ steps: Int) {
        guard isOpen, isSwipeSession else { return }
        applySwipeSteps(steps)
        commit()
    }

    private func applySwipeSteps(_ steps: Int) {
        guard !windows.isEmpty else { return }
        let count = windows.count
        let newIndex: Int
        if configStore.config.switcher.wrapSelection {
            newIndex = ((swipeBaseIndex + steps) % count + count) % count
        } else {
            newIndex = min(max(swipeBaseIndex + steps, 0), count - 1)
        }
        guard newIndex != selectedIndex else { return }
        selectedIndex = newIndex
        viewModel.selectedIndex = newIndex
    }

    // MARK: - Session

    private func open(waitForModifierRelease: Bool, swipeSession: Bool = false) {
        guard !isOpen else { return }
        guard PermissionsManager.isAccessibilityTrusted else {
            FeedbackHUD.shared.show(L10n.t("hud.needAccessibility.switch"), symbolName: "exclamationmark.triangle.fill", duration: 2.2)
            return
        }
        let context = windowManager.buildSwitchingContext()
        guard !context.windows.isEmpty else {
            FeedbackHUD.shared.show(L10n.t("hud.noWindows"), symbolName: "exclamationmark.triangle.fill")
            return
        }

        windows = context.windows
        selectedIndex = context.initialIndex
        swipeBaseIndex = selectedIndex
        isSwipeSession = swipeSession
        let appearance = configStore.config.appearance
        let systemIsDark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let hintText = swipeSession
            ? L10n.t("switcher.hint.swipe")
            : L10n.t("switcher.hint.keys")
        viewModel.update(
            windows: windows,
            selectedIndex: selectedIndex,
            appearance: appearance,
            hintText: hintText,
            systemIsDark: systemIsDark
        )

        let panel = makePanelIfNeeded()
        position(panel: panel, appearance: appearance)

        isOpen = true
        thumbnailSessionToken &+= 1
        didLogThumbnailFailure = false
        scrollAccumulator = 0
        ignoreHoverUntil = Date().addingTimeInterval(0.25)
        panel.alphaValue = 0
        panel.makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = max(0.01, min(appearance.animationSpeed, 0.5))
            panel.animator().alphaValue = 1
        }
        AppLog.switcher.info("switcher opened with \(self.windows.count, privacy: .public) windows, selected=\(self.selectedIndex, privacy: .public), swipeSession=\(swipeSession, privacy: .public)")

        if waitForModifierRelease && configStore.config.switcher.confirmOnModifierRelease {
            startModifierReleaseMonitor()
        } else {
            stopModifierTimer()
        }

        if appearance.contentMode == .windowThumbnail {
            startThumbnailUpdates()
        }
    }

    // MARK: - Live window thumbnails

    /// Periodically recaptures the windows shown in the panel while it is open.
    /// The first capture happens immediately, so previews appear within a few frames of opening.
    private func startThumbnailUpdates() {
        thumbnailTask?.cancel()
        thumbnailTask = nil
        guard isOpen, configStore.config.appearance.contentMode == .windowThumbnail else { return }
        guard WindowThumbnailProvider.hasScreenRecordingPermission else {
            if !didWarnScreenRecording {
                didWarnScreenRecording = true
                FeedbackHUD.shared.show(L10n.t("hud.thumbnailPermissionFallback"), symbolName: "record.circle", duration: 2.8)
                AppLog.thumbnails.info("screen recording permission missing; using app icons")
            }
            return
        }

        let token = thumbnailSessionToken
        let ids = windows.map(\.id)
        AppLog.thumbnails.info("live thumbnails started for \(ids.count, privacy: .public) window(s)")
        thumbnailTask = Task { [weak self] in
            while !Task.isCancelled {
                let images = await WindowThumbnailProvider.captureThumbnails(for: ids)
                if Task.isCancelled { break }
                await MainActor.run {
                    guard let self, self.isOpen, self.thumbnailSessionToken == token else { return }
                    if images.isEmpty {
                        if !self.didLogThumbnailFailure {
                            self.didLogThumbnailFailure = true
                            AppLog.thumbnails.error("thumbnail capture returned no images")
                        }
                    } else {
                        var converted: [CGWindowID: NSImage] = [:]
                        for (id, cgImage) in images {
                            converted[id] = NSImage(
                                cgImage: cgImage,
                                size: NSSize(width: CGFloat(cgImage.width), height: CGFloat(cgImage.height))
                            )
                        }
                        self.viewModel.applyThumbnails(converted)
                    }
                }
                try? await Task.sleep(nanoseconds: Self.thumbnailRefreshInterval)
            }
        }
    }

    private func stopThumbnailUpdates() {
        thumbnailTask?.cancel()
        thumbnailTask = nil
    }

    private func commit(index: Int? = nil) {
        guard isOpen else { return }
        let targetIndex = index ?? selectedIndex
        guard windows.indices.contains(targetIndex) else {
            cancel()
            return
        }
        let target = windows[targetIndex]
        closePanel()
        let focused = windowManager.focus(target)
        AppLog.switcher.info("committed window id=\(target.id, privacy: .public) app=\(target.appName, privacy: .public) focused=\(focused, privacy: .public)")
        if !focused {
            FeedbackHUD.shared.show(L10n.t("hud.cannotSwitch"), symbolName: "exclamationmark.triangle.fill")
        }
    }

    private func cancel() {
        guard isOpen else { return }
        AppLog.switcher.info("switcher cancelled")
        closePanel()
    }

    private func closePanel() {
        isOpen = false
        isSwipeSession = false
        thumbnailSessionToken &+= 1
        stopThumbnailUpdates()
        stopModifierTimer()
        windows = []
        guard let panel else { return }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.08
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self, weak panel] in
            guard let self, let panel, !self.isOpen else { return }
            panel.orderOut(nil)
        })
    }

    // MARK: - Selection

    private func cycle(by step: Int) {
        guard isOpen, !windows.isEmpty else { return }
        let count = windows.count
        var newIndex = selectedIndex + step
        if configStore.config.switcher.wrapSelection {
            newIndex = ((newIndex % count) + count) % count
        } else {
            newIndex = min(max(newIndex, 0), count - 1)
        }
        guard newIndex != selectedIndex else { return }
        selectedIndex = newIndex
        viewModel.selectedIndex = newIndex
    }

    private func hover(_ index: Int) {
        guard isOpen, Date() >= ignoreHoverUntil, windows.indices.contains(index), index != selectedIndex else {
            return
        }
        selectedIndex = index
        viewModel.selectedIndex = index
    }

    // MARK: - Input

    private func handleKeyDown(_ event: NSEvent) {
        guard isOpen else { return }
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        switch event.keyCode {
        case 53: // Esc
            cancel()
        case 36, 76: // Return / keypad Enter
            commit()
        case 48: // Tab
            cycle(by: modifiers.contains(.shift) ? -1 : 1)
        case 124, 125: // Right / Down
            cycle(by: 1)
        case 123, 126: // Left / Up
            cycle(by: -1)
        default:
            NSSound.beep()
        }
    }

    private func handleScroll(_ event: NSEvent) {
        guard isOpen else { return }
        let delta = event.scrollingDeltaY
        guard abs(delta) > 0.001 else { return }
        scrollAccumulator += delta
        let threshold: CGFloat = event.hasPreciseScrollingDeltas ? 24 : 4
        if abs(scrollAccumulator) >= threshold {
            cycle(by: scrollAccumulator > 0 ? 1 : -1)
            scrollAccumulator = 0
        }
    }

    // MARK: - Modifier release tracking

    private func startModifierReleaseMonitor() {
        stopModifierTimer()
        let required = requiredModifierFlags(configStore.config.hotkey.modifiers)
        guard !required.isEmpty else { return }
        let current = CGEventSource.flagsState(.combinedSessionState)
        sawRequiredModifier = current.intersection(required) == required
        modifierMonitorStart = ProcessInfo.processInfo.systemUptime
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.pollModifiers(required: required)
        }
        timer.tolerance = 0.01
        RunLoop.main.add(timer, forMode: .common)
        modifierTimer = timer
    }

    private func pollModifiers(required: CGEventFlags) {
        guard isOpen else {
            stopModifierTimer()
            return
        }
        let flags = CGEventSource.flagsState(.combinedSessionState)
        let held = flags.intersection(required) == required
        if held {
            sawRequiredModifier = true
            return
        }
        if !sawRequiredModifier {
            // A Carbon hotkey always fires with its modifiers held. If flagsState lags
            // behind, assume they were held after a short grace period so releasing
            // the modifier still commits instead of leaving the panel stuck open.
            if ProcessInfo.processInfo.systemUptime - modifierMonitorStart > 0.12 {
                sawRequiredModifier = true
            }
            return
        }
        if configStore.config.switcher.confirmOnModifierRelease {
            commit()
        }
    }

    private func stopModifierTimer() {
        modifierTimer?.invalidate()
        modifierTimer = nil
    }

    private func requiredModifierFlags(_ modifiers: HotkeyModifiers) -> CGEventFlags {
        var flags: CGEventFlags = []
        if modifiers.contains(.command) { flags.insert(.maskCommand) }
        if modifiers.contains(.option) { flags.insert(.maskAlternate) }
        if modifiers.contains(.control) { flags.insert(.maskControl) }
        // Shift is intentionally excluded: releasing Shift first should not commit a ⌥⇧Tab-style shortcut.
        return flags
    }

    // MARK: - Panel and layout

    private func makePanelIfNeeded() -> SwitcherPanel {
        if let panel {
            return panel
        }
        let panel = SwitcherPanel()
        let rootView = SwitcherView(
            model: viewModel,
            onHover: { [weak self] index in self?.hover(index) },
            onSelect: { [weak self] index in self?.commit(index: index) }
        )
        let hosting = NSHostingView(rootView: rootView)
        hosting.autoresizingMask = [.width, .height]
        panel.contentView = hosting
        panel.onKeyDown = { [weak self] event in self?.handleKeyDown(event) }
        panel.onScrollWheel = { [weak self] event in self?.handleScroll(event) }
        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: panel,
            queue: .main
        ) { [weak self] _ in
            guard let self, self.isOpen else { return }
            self.cancel()
        }
        self.panel = panel
        self.hostingView = hosting
        return panel
    }

    private func position(panel: SwitcherPanel, appearance: AppearanceConfig) {
        let size = viewModel.panelSize
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main ?? NSScreen.screens.first
        guard let visible = screen?.visibleFrame else { return }
        let x = visible.midX - size.width / 2
        let y: CGFloat
        switch appearance.panelPosition {
        case .center:
            y = visible.midY - size.height / 2
        case .top:
            y = visible.maxY - size.height - 16
        case .bottom:
            y = visible.minY + 16
        }
        panel.setFrame(NSRect(x: round(x), y: round(y), width: size.width, height: size.height), display: true)
        hostingView?.frame = NSRect(origin: .zero, size: size)
    }
}
