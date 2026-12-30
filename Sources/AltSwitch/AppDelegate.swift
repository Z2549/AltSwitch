import AppKit
import Combine
import AltSwitchCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let configStore = ConfigStore()
    private let status = AppStatus()

    private lazy var windowManager = WindowManager(configStore: configStore)
    private var gestureService: GestureService!
    private var actionExecutor: ActionExecutor!
    private var switcherController: SwitcherController!
    private var hotkeyManager: HotkeyManager!
    private var settingsWindowController: SettingsWindowController!
    private var statusBarController: StatusBarController!

    private var cancellables = Set<AnyCancellable>()
    private var permissionTimer: Timer?
    private let isSelfTest = CommandLine.arguments.contains("--self-test")

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        L10n.language = configStore.config.language
        buildMainMenu()

        gestureService = GestureService(bindings: configStore.config.gestures)
        actionExecutor = ActionExecutor(windowManager: windowManager)
        switcherController = SwitcherController(windowManager: windowManager, configStore: configStore)
        hotkeyManager = HotkeyManager()

        hotkeyManager.onPressed = { [weak self] in
            self?.switcherController.handleHotkeyPressed()
        }
        gestureService.onAction = { [weak self] action, _ in
            self?.actionExecutor.perform(action)
        }
        gestureService.onSwipeBegan = { [weak self] binding in
            self?.switcherController.handleSwipeBegan(binding: binding)
        }
        gestureService.onSwipeStep = { [weak self] steps in
            self?.switcherController.handleSwipeStep(steps)
        }
        gestureService.onSwipeEnded = { [weak self] steps in
            self?.switcherController.handleSwipeEnded(steps)
        }
        actionExecutor.onOpenSwitcher = { [weak self] in
            self?.switcherController.openFromGesture()
        }

        settingsWindowController = SettingsWindowController(
            configStore: configStore,
            gestureService: gestureService,
            status: status
        )
        statusBarController = StatusBarController(
            status: status,
            gestureService: gestureService,
            configStore: configStore,
            onOpenSwitcher: { [weak self] in self?.switcherController.openFromGesture() },
            onOpenSettings: { [weak self] tab in self?.settingsWindowController.show(tab: tab) },
            onRestartGestureEngine: { [weak self] in
                guard let self else { return }
                self.gestureService.stop()
                self.gestureService.start()
            }
        )

        bindConfiguration()
        gestureService.start()

        status.accessibilityTrusted = PermissionsManager.isAccessibilityTrusted
        status.screenRecordingGranted = PermissionsManager.isScreenRecordingGranted
        applyHotkey(configStore.config.hotkey)
        startPermissionPolling()

        if CommandLine.arguments.contains("--test-sleep-wake") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
                self?.gestureService.simulateSleepWakeForDiagnostics()
            }
        }

        if isSelfTest {
            scheduleSelfTest()
        } else {
            let defaults = UserDefaults.standard
            let firstLaunch = !defaults.bool(forKey: "AltSwitch.hasLaunched")
            defaults.set(true, forKey: "AltSwitch.hasLaunched")

            if !status.accessibilityTrusted {
                PermissionsManager.promptAccessibilityIfNeeded()
                settingsWindowController.show(tab: .permissions)
            } else if firstLaunch {
                settingsWindowController.show(tab: .general)
            }
        }

        AppLog.lifecycle.info(
            "launched; accessibility=\(self.status.accessibilityTrusted, privacy: .public) screenRecording=\(self.status.screenRecordingGranted, privacy: .public) hotkey=\(self.configStore.config.hotkey.displayString, privacy: .public) gestureEngine=\(self.gestureService.isRunning, privacy: .public)"
        )
    }

    func applicationWillTerminate(_ notification: Notification) {
        permissionTimer?.invalidate()
        gestureService?.stop()
        hotkeyManager?.unregister()
        windowManager.flushMRU()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            settingsWindowController.show()
        }
        return true
    }

    // MARK: - Wiring

    private func bindConfiguration() {
        configStore.$config
            .map(\.gestures)
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] gestures in
                self?.gestureService.updateBindings(gestures)
            }
            .store(in: &cancellables)

        configStore.$config
            .map(\.hotkey)
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] hotkey in
                self?.applyHotkey(hotkey)
            }
            .store(in: &cancellables)

        configStore.$config
            .map(\.language)
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] language in
                L10n.language = language
                self?.buildMainMenu()
            }
            .store(in: &cancellables)

        status.$isRecordingHotkey
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] recording in
                guard let self else { return }
                if recording {
                    self.hotkeyManager.unregister()
                    self.status.hotkeyRegistered = false
                    self.status.hotkeyError = nil
                } else {
                    self.applyHotkey(self.configStore.config.hotkey)
                }
            }
            .store(in: &cancellables)
    }

    private func applyHotkey(_ hotkey: HotkeyConfig) {
        guard !status.isRecordingHotkey else { return }
        let registered = hotkeyManager.register(hotkey)
        status.hotkeyRegistered = registered
        status.hotkeyError = registered ? nil : L10n.t("hud.hotkeyRegisterFailed", hotkey.displayString)
    }

    private func startPermissionPolling() {
        permissionTimer?.invalidate()
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            let trusted = PermissionsManager.isAccessibilityTrusted
            if trusted != self.status.accessibilityTrusted {
                self.status.accessibilityTrusted = trusted
                AppLog.lifecycle.info("accessibility permission changed: \(trusted, privacy: .public)")
                if trusted {
                    FeedbackHUD.shared.show(L10n.t("hud.accessibilityGranted"), symbolName: "checkmark.shield.fill")
                    self.gestureService.refreshSystemEventSuppression()
                }
            }
            let screenRecording = PermissionsManager.isScreenRecordingGranted
            if screenRecording != self.status.screenRecordingGranted {
                self.status.screenRecordingGranted = screenRecording
                AppLog.lifecycle.info("screen recording permission changed: \(screenRecording, privacy: .public)")
                if screenRecording {
                    FeedbackHUD.shared.show(L10n.t("hud.screenRecordingGranted"), symbolName: "record.circle.fill")
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        permissionTimer = timer
    }

    // MARK: - Self test (diagnostics for local verification via `--self-test`)

    private func scheduleSelfTest() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.runSelfTest()
        }
    }

    private func runSelfTest() {
        let outputURL = configStore.directoryURL.appendingPathComponent("self-test.log")
        var lines: [String] = []
        lines.append("date=\(ISO8601DateFormatter().string(from: Date()))")
        let trusted = AXIsProcessTrusted()
        lines.append("accessibilityTrusted=\(trusted)")
        lines.append("screenRecordingTrusted=\(PermissionsManager.isScreenRecordingGranted)")
        lines.append("language=\(L10n.language.rawValue) resolved=\(L10n.resolvedLanguageCode())")
        lines.append("localizationSample: tab=\(L10n.t("tab.general")) en=\(L10n.localized("tab.general", language: "en")) zh=\(L10n.localized("tab.general", language: "zh-Hans"))")
        lines.append("contentMode=\(configStore.config.appearance.contentMode.rawValue)")
        lines.append("hotkeyRegistered=\(status.hotkeyRegistered)")
        lines.append("gestureEngineRunning=\(gestureService.isRunning) devices=\(gestureService.deviceCount)")
        lines.append("systemEventSuppression=\(gestureService.isSystemEventSuppressionActive)")

        guard trusted else {
            lines.append("AX permission not granted; skipping window and switcher checks")
            writeSelfTest(lines, to: outputURL)
            return
        }

        let all = windowManager.enumerateWindows(includeMinimized: true)
        lines.append("enumeratedWindows=\(all.count)")
        for window in all.prefix(80) {
            lines.append("  window id=\(window.id) pid=\(window.pid) app=\(window.appName) title=\(window.title) minimized=\(window.isMinimized)")
        }
        let context = windowManager.buildSwitchingContext()
        lines.append("switchingContext count=\(context.windows.count) frontIndex=\(context.frontIndex.map(String.init) ?? "nil") initialIndex=\(context.initialIndex)")
        lines.append("switchingOrder=" + context.windows.prefix(12).map { "\($0.appName)[\($0.title)]" }.joined(separator: " > "))

        switcherController.openFromGesture()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in
            guard let self else { return }
            let sizes = self.ownOnScreenWindowSizes()
            lines.append("switcherOnScreenWindows=\(sizes.count) sizes=\(sizes.map { "\(Int($0.width))x\(Int($0.height))" }.joined(separator: ","))")
            lines.append("thumbnailsCaptured=\(self.switcherController.thumbnailCountForDiagnostics)")
            self.switcherController.cancelForDiagnostics()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                let afterClose = self.ownOnScreenWindowSizes()
                lines.append("afterCloseOnScreenWindows=\(afterClose.count)")
                self.writeSelfTest(lines, to: outputURL)
            }
        }
    }

    private func ownOnScreenWindowSizes() -> [CGSize] {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else {
            return []
        }
        let ownPID = ProcessInfo.processInfo.processIdentifier
        return list.compactMap { info in
            guard let ownerPID = info[kCGWindowOwnerPID as String] as? NSNumber,
                  ownerPID.int32Value == ownPID,
                  let bounds = info[kCGWindowBounds as String] as? [String: Any],
                  let width = bounds["Width"] as? NSNumber,
                  let height = bounds["Height"] as? NSNumber else {
                return nil
            }
            return CGSize(width: CGFloat(width.doubleValue), height: CGFloat(height.doubleValue))
        }
    }

    private func writeSelfTest(_ lines: [String], to url: URL) {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try lines.joined(separator: "\n").appending("\n").write(to: url, atomically: true, encoding: .utf8)
            AppLog.lifecycle.info("self-test report written to \(url.path, privacy: .public)")
        } catch {
            AppLog.lifecycle.error("failed to write self-test report: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: - Main menu

    private func buildMainMenu() {
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu(title: "AltSwitch")
        let aboutItem = NSMenuItem(title: L10n.t("mainMenu.about"), action: #selector(showAbout), keyEquivalent: "")
        aboutItem.target = self
        appMenu.addItem(aboutItem)
        let settingsItem = NSMenuItem(title: L10n.t("menu.settings"), action: #selector(openSettingsFromMenu), keyEquivalent: ",")
        settingsItem.target = self
        appMenu.addItem(settingsItem)
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L10n.t("mainMenu.hide"), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: L10n.t("menu.quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: L10n.t("mainMenu.edit"))
        editMenu.addItem(withTitle: L10n.t("mainMenu.edit.undo"), action: Selector(("undo:")), keyEquivalent: "z")
        let redoItem = NSMenuItem(title: L10n.t("mainMenu.edit.redo"), action: Selector(("redo:")), keyEquivalent: "z")
        redoItem.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(redoItem)
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: L10n.t("mainMenu.edit.cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: L10n.t("mainMenu.edit.copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: L10n.t("mainMenu.edit.paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: L10n.t("mainMenu.edit.selectAll"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu

        let windowItem = NSMenuItem()
        mainMenu.addItem(windowItem)
        let windowMenu = NSMenu(title: L10n.t("mainMenu.window"))
        windowMenu.addItem(withTitle: L10n.t("mainMenu.window.close"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowMenu.addItem(withTitle: L10n.t("mainMenu.window.minimize"), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowItem.submenu = windowMenu

        NSApp.mainMenu = mainMenu
    }

    @objc private func showAbout() {
        settingsWindowController.show(tab: .permissions)
    }

    @objc private func openSettingsFromMenu() {
        settingsWindowController.show()
    }
}
