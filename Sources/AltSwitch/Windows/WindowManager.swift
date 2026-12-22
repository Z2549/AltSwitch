import AppKit
import ApplicationServices
import AltSwitchCore

@_silgen_name("_AXUIElementGetWindow")
private func _AXUIElementGetWindow(_ element: AXUIElement, _ windowID: UnsafeMutablePointer<CGWindowID>) -> AXError

struct ManagedWindow: Identifiable {
    let id: CGWindowID
    let pid: pid_t
    let appName: String
    let bundleID: String?
    let title: String
    let isMinimized: Bool
    let axWindow: AXUIElement
    let icon: NSImage?
}

struct SwitchingContext {
    let windows: [ManagedWindow]
    let frontIndex: Int?

    var initialIndex: Int {
        guard !windows.isEmpty else { return 0 }
        if let frontIndex, windows.count > 1 {
            return (frontIndex + 1) % windows.count
        }
        return 0
    }
}

/// Owns accessibility-based window discovery, focusing/minimizing, and MRU ordering.
final class WindowManager {
    private let configStore: ConfigStore
    private let ownPID: pid_t = ProcessInfo.processInfo.processIdentifier
    private var mru: MRUTracker
    private var iconCache: [String: NSImage] = [:]
    private var pendingSave: DispatchWorkItem?

    init(configStore: ConfigStore) {
        self.configStore = configStore
        self.mru = MRUTracker(ids: configStore.loadRecentWindowIDs())
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(applicationDidActivate(_:)),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
    }

    deinit {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        flushMRU()
    }

    func flushMRU() {
        pendingSave?.cancel()
        pendingSave = nil
        configStore.saveRecentWindowIDs(mru.recency)
    }

    // MARK: - Switching data

    func buildSwitchingContext() -> SwitchingContext {
        guard AXIsProcessTrusted() else {
            return SwitchingContext(windows: [], frontIndex: nil)
        }
        let frontmost = NSWorkspace.shared.frontmostApplication
        let frontWindowID = currentFrontmostWindowID()
        if let frontWindowID {
            touchMRU(frontWindowID)
        }
        let all = enumerateWindows(includeMinimized: configStore.config.switcher.includeMinimizedWindows)
        let ordered = mru.ordered(all, fallbackIDs: zOrderedOnScreenWindowIDs(), id: \.id)
        let frontIndex: Int?
        if let frontWindowID, frontmost?.processIdentifier != ownPID {
            frontIndex = ordered.firstIndex { $0.id == frontWindowID }
        } else {
            frontIndex = nil
        }
        return SwitchingContext(windows: ordered, frontIndex: frontIndex)
    }

    /// Switches to the window `step` positions away in MRU order (+1 next, -1 previous).
    @discardableResult
    func switchWindow(step: Int) -> Bool {
        let context = buildSwitchingContext()
        guard !context.windows.isEmpty else { return false }
        let count = context.windows.count
        guard count > 1 else {
            focus(context.windows[0])
            return true
        }
        let targetIndex: Int
        if let frontIndex = context.frontIndex {
            targetIndex = (frontIndex + step % count + count) % count
        } else {
            targetIndex = step >= 0 ? 0 : count - 1
        }
        let target = context.windows[targetIndex]
        let focused = focus(target)
        if focused {
            touchMRU(target.id)
        }
        return focused
    }

    /// The focused window of the frontmost non-AltSwitch app, if available.
    func frontmostExternalWindowID() -> CGWindowID? {
        currentFrontmostWindowID()
    }

    // MARK: - Window enumeration

    func enumerateWindows(includeMinimized: Bool) -> [ManagedWindow] {
        guard AXIsProcessTrusted() else { return [] }
        let apps = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && $0.processIdentifier != ownPID
        }
        var results: [ManagedWindow] = []
        for app in apps {
            let pid = app.processIdentifier
            let appElement = AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(appElement, 0.25)
            guard let axWindows = copyWindows(of: appElement) else { continue }
            let appName = app.localizedName ?? app.bundleIdentifier ?? L10n.t("window.appFallback")
            let bundleID = app.bundleIdentifier
            for axWindow in axWindows {
                guard let windowID = windowID(of: axWindow) else { continue }
                guard isStandardWindow(axWindow) else { continue }
                let minimized = boolAttribute(axWindow, kAXMinimizedAttribute as String) ?? false
                if minimized && !includeMinimized { continue }
                let rawTitle = (stringAttribute(axWindow, kAXTitleAttribute as String) ?? "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let size = sizeAttribute(axWindow) ?? .zero
                if rawTitle.isEmpty {
                    // Keep untitled windows only when they are clearly real, visible windows.
                    if minimized || size.width < 200 || size.height < 120 { continue }
                }
                if !minimized && (size.width < 80 || size.height < 50) { continue }
                results.append(
                    ManagedWindow(
                        id: windowID,
                        pid: pid,
                        appName: appName,
                        bundleID: bundleID,
                        title: rawTitle.isEmpty ? L10n.t("window.untitled") : rawTitle,
                        isMinimized: minimized,
                        axWindow: axWindow,
                        icon: icon(for: app)
                    )
                )
            }
        }
        return results
    }

    private func isStandardWindow(_ element: AXUIElement) -> Bool {
        let subrole = stringAttribute(element, kAXSubroleAttribute as String)
        if subrole == (kAXStandardWindowSubrole as String) {
            return true
        }
        // Some apps omit the subrole; accept plain AXWindow elements that also look like content windows.
        let role = stringAttribute(element, kAXRoleAttribute as String)
        return subrole == nil && role == (kAXWindowRole as String)
    }

    private func currentFrontmostWindowID() -> CGWindowID? {
        guard AXIsProcessTrusted(),
              let frontmost = NSWorkspace.shared.frontmostApplication,
              frontmost.processIdentifier != ownPID else {
            return nil
        }
        return focusedWindowID(pid: frontmost.processIdentifier)
    }

    private func focusedWindowID(pid: pid_t) -> CGWindowID? {
        let appElement = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(appElement, 0.25)
        guard let focused = elementAttribute(appElement, kAXFocusedWindowAttribute as String) else {
            return nil
        }
        return windowID(of: focused)
    }

    private func zOrderedOnScreenWindowIDs() -> [CGWindowID] {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return []
        }
        var ids: [CGWindowID] = []
        for info in list {
            guard (info[kCGWindowLayer as String] as? Int) == 0,
                  let number = info[kCGWindowNumber as String] as? NSNumber,
                  let ownerPID = info[kCGWindowOwnerPID as String] as? NSNumber,
                  pid_t(ownerPID.int32Value) != ownPID else {
                continue
            }
            ids.append(number.uint32Value)
        }
        return ids
    }

    private func icon(for app: NSRunningApplication) -> NSImage? {
        let key = app.bundleIdentifier ?? "pid-\(app.processIdentifier)"
        if let cached = iconCache[key] { return cached }
        let image = app.icon ?? app.bundleURL.map { NSWorkspace.shared.icon(forFile: $0.path) }
        if let image {
            iconCache[key] = image
        }
        return image
    }

    // MARK: - Actions

    @discardableResult
    func focus(_ window: ManagedWindow) -> Bool {
        guard AXIsProcessTrusted() else {
            AppLog.windows.error("focus failed: accessibility not trusted")
            return false
        }
        guard let app = NSRunningApplication(processIdentifier: window.pid) else {
            return false
        }
        if app.isHidden {
            app.unhide()
        }
        if window.isMinimized {
            let error = AXUIElementSetAttributeValue(window.axWindow, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
            if error != .success {
                AppLog.windows.error("unminimize failed for window \(window.id): \(error.rawValue)")
            }
        }
        let appElement = AXUIElementCreateApplication(window.pid)
        AXUIElementSetMessagingTimeout(appElement, 0.25)
        AXUIElementSetAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, window.axWindow)
        _ = app.activate(options: [.activateAllWindows])
        AXUIElementSetAttributeValue(window.axWindow, kAXMainAttribute as CFString, kCFBooleanTrue)
        let raiseError = AXUIElementPerformAction(window.axWindow, kAXRaiseAction as CFString)
        AXUIElementSetAttributeValue(window.axWindow, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        if raiseError != .success {
            AppLog.windows.error("raise failed for window \(window.id): \(raiseError.rawValue)")
        }
        let focused = raiseError == .success || raiseError == .cannotComplete
        if focused {
            touchMRU(window.id)
        }
        AppLog.windows.info("focused window id=\(window.id, privacy: .public) app=\(window.appName, privacy: .public) focused=\(focused, privacy: .public)")
        return focused
    }

    /// Minimizes the frontmost window. Returns whether it succeeded and a user-facing message.
    func minimizeFrontWindow() -> (success: Bool, message: String) {
        guard AXIsProcessTrusted() else {
            return (false, L10n.t("window.minimize.needAccessibility"))
        }
        guard let frontmost = NSWorkspace.shared.frontmostApplication else {
            return (false, L10n.t("window.minimize.noFrontmost"))
        }
        if frontmost.processIdentifier == ownPID {
            if let keyWindow = NSApp.keyWindow {
                keyWindow.miniaturize(nil)
                return (true, L10n.t("window.minimize.success"))
            }
            return (false, L10n.t("window.minimize.noFrontmost"))
        }

        let appElement = AXUIElementCreateApplication(frontmost.processIdentifier)
        AXUIElementSetMessagingTimeout(appElement, 0.25)
        var target = elementAttribute(appElement, kAXFocusedWindowAttribute as String)
        if target == nil, let windows = copyWindows(of: appElement) {
            target = windows.first { window in
                isStandardWindow(window) && !(boolAttribute(window, kAXMinimizedAttribute as String) ?? false)
            }
        }
        guard let target else {
            return (false, L10n.t("window.minimize.notFound"))
        }
        let error = AXUIElementSetAttributeValue(target, kAXMinimizedAttribute as CFString, kCFBooleanTrue)
        if error == .success {
            AppLog.windows.info("minimized front window of \(frontmost.localizedName ?? "app", privacy: .public)")
            return (true, L10n.t("window.minimize.success"))
        }
        AppLog.windows.error("AX minimize failed: \(error.rawValue); falling back to Command-M")
        if synthesizeCommandM() {
            return (true, L10n.t("window.minimize.success"))
        }
        return (false, L10n.t("window.minimize.cannot"))
    }

    /// Sends ⌘M to the frontmost app as a fallback when AX minimize is refused.
    private func synthesizeCommandM() -> Bool {
        guard AXIsProcessTrusted() else { return false }
        guard let source = CGEventSource(stateID: .hidSystemState) else { return false }
        let keyCode: CGKeyCode = 46 // M
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) else {
            return false
        }
        down.flags = .maskCommand
        up.flags = .maskCommand
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
        return true
    }

    // MARK: - MRU tracking

    @objc private func applicationDidActivate(_ notification: Notification) {
        guard AXIsProcessTrusted(),
              let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app.processIdentifier != ownPID else {
            return
        }
        if let windowID = focusedWindowID(pid: app.processIdentifier) {
            touchMRU(windowID)
        }
    }

    private func touchMRU(_ windowID: CGWindowID) {
        let previousFront = mru.recency.first
        mru.touch(windowID)
        guard previousFront != windowID else { return }
        pendingSave?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.configStore.saveRecentWindowIDs(self.mru.recency)
        }
        pendingSave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    // MARK: - AX helpers

    private func stringAttribute(_ element: AXUIElement, _ attribute: String) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else {
            return nil
        }
        return value as? String
    }

    private func boolAttribute(_ element: AXUIElement, _ attribute: String) -> Bool? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else {
            return nil
        }
        return (value as? NSNumber)?.boolValue
    }

    private func elementAttribute(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success,
              let value,
              CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return nil
        }
        return unsafeBitCast(value, to: AXUIElement.self)
    }

    private func copyWindows(of appElement: AXUIElement) -> [AXUIElement]? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &value) == .success,
              let value else {
            return nil
        }
        return value as? [AXUIElement]
    }

    private func sizeAttribute(_ element: AXUIElement) -> CGSize? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &value) == .success,
              let value,
              CFGetTypeID(value) == AXValueGetTypeID() else {
            return nil
        }
        var size = CGSize.zero
        guard AXValueGetValue(value as! AXValue, .cgSize, &size) else { return nil }
        return size
    }

    private func windowID(of element: AXUIElement) -> CGWindowID? {
        var windowID: CGWindowID = 0
        let error = _AXUIElementGetWindow(element, &windowID)
        guard error == .success, windowID != 0 else { return nil }
        return windowID
    }
}
