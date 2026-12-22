import AppKit
import ApplicationServices

enum SystemUIActions {
    /// Launches the system Mission Control app through LaunchServices.
    /// CoreDockSendNotification("com.apple.exposelauncher") had no visible effect on
    /// macOS 27, while launching Mission Control.app is the standard supported route.
    static func missionControl() {
        let appURL = URL(fileURLWithPath: "/System/Applications/Mission Control.app")
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.openApplication(at: appURL, configuration: configuration) { _, error in
            if let error {
                AppLog.actions.error("openApplication(Mission Control) failed: \(error.localizedDescription, privacy: .public); falling back to Control-Up")
                postKey(keyCode: 126, flags: .maskControl) // Up arrow + Control
            } else {
                AppLog.actions.info("requested Mission Control via LaunchServices")
            }
        }
    }

    /// App Exposé is triggered through the system's default Control-Down shortcut.
    static func appExpose() {
        postKey(keyCode: 125, flags: .maskControl) // Down arrow + Control
        AppLog.actions.info("requested App Exposé via Control-Down")
    }

    /// Show Desktop is triggered through the system's default F11 shortcut.
    static func showDesktop() {
        postKey(keyCode: 103, flags: []) // F11
        AppLog.actions.info("requested Show Desktop via F11")
    }

    private static func postKey(keyCode: CGKeyCode, flags: CGEventFlags) {
        guard let source = CGEventSource(stateID: .hidSystemState) else { return }
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) else {
            return
        }
        down.flags = flags
        up.flags = flags
        down.post(tap: .cghidEventTap)
        usleep(12_000)
        up.post(tap: .cghidEventTap)
    }
}
