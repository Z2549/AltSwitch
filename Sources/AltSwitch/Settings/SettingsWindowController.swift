import AppKit
import SwiftUI
import AltSwitchCore

final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let status: AppStatus

    init(configStore: ConfigStore, gestureService: GestureService, status: AppStatus) {
        self.status = status
        let rootView = SettingsView(configStore: configStore, gestureService: gestureService, status: status)
        let hostingController = NSHostingController(rootView: rootView)
        let window = NSWindow(contentViewController: hostingController)
        window.title = "AltSwitch 设置"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.setContentSize(NSSize(width: 720, height: 640))
        window.minSize = NSSize(width: 680, height: 560)
        window.isReleasedWhenClosed = false
        window.tabbingMode = .disallowed
        window.center()
        super.init(window: window)
        window.delegate = self
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show(tab: SettingsTab? = nil) {
        if let tab {
            status.selectedTab = tab
        }
        NSApp.activate(ignoringOtherApps: true)
        guard let window else { return }
        if !window.isVisible {
            window.center()
        }
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        if status.isRecordingHotkey {
            status.hotkeyRecordingMessage = nil
            status.isRecordingHotkey = false
        }
    }
}
