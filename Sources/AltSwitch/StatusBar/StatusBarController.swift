import AppKit
import AltSwitchCore

/// Menu bar entry point: switch windows, open settings, inspect status, restart gestures, quit.
final class StatusBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let status: AppStatus
    private let gestureService: GestureService
    private let configStore: ConfigStore

    private let onOpenSwitcher: () -> Void
    private let onOpenSettings: (SettingsTab?) -> Void
    private let onRestartGestureEngine: () -> Void

    private var switcherItem: NSMenuItem?
    private var permissionItem: NSMenuItem?
    private var engineItem: NSMenuItem?
    private var hotkeyItem: NSMenuItem?

    init(
        status: AppStatus,
        gestureService: GestureService,
        configStore: ConfigStore,
        onOpenSwitcher: @escaping () -> Void,
        onOpenSettings: @escaping (SettingsTab?) -> Void,
        onRestartGestureEngine: @escaping () -> Void
    ) {
        self.status = status
        self.gestureService = gestureService
        self.configStore = configStore
        self.onOpenSwitcher = onOpenSwitcher
        self.onOpenSettings = onOpenSettings
        self.onRestartGestureEngine = onRestartGestureEngine
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: "rectangle.stack", accessibilityDescription: "AltSwitch")
            image?.isTemplate = true
            button.image = image
            button.toolTip = "AltSwitch — 窗口切换与触控板手势"
        }

        let menu = NSMenu()
        menu.delegate = self

        let switchItem = NSMenuItem(title: "切换窗口", action: #selector(openSwitcher), keyEquivalent: "")
        switchItem.target = self
        menu.addItem(switchItem)
        switcherItem = switchItem

        let settingsItem = NSMenuItem(title: "设置…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let restartItem = NSMenuItem(title: "重启手势引擎", action: #selector(restartGestureEngine), keyEquivalent: "")
        restartItem.target = self
        menu.addItem(restartItem)

        menu.addItem(.separator())

        let hotkeyItem = NSMenuItem(title: "快捷键", action: nil, keyEquivalent: "")
        hotkeyItem.isEnabled = false
        menu.addItem(hotkeyItem)
        self.hotkeyItem = hotkeyItem

        let permissionItem = NSMenuItem(title: "辅助功能权限", action: #selector(openPermissions), keyEquivalent: "")
        permissionItem.target = self
        menu.addItem(permissionItem)
        self.permissionItem = permissionItem

        let engineItem = NSMenuItem(title: "手势引擎", action: nil, keyEquivalent: "")
        engineItem.isEnabled = false
        menu.addItem(engineItem)
        self.engineItem = engineItem

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "退出 AltSwitch", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quitItem.target = NSApp
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let hotkey = configStore.config.hotkey.displayString
        switcherItem?.title = "切换窗口（\(hotkey)）"
        hotkeyItem?.title = "全局快捷键：\(hotkey)（\(status.hotkeyRegistered ? "已生效" : "未生效")）"
        permissionItem?.title = "辅助功能权限：\(status.accessibilityTrusted ? "已授权" : "未授权（点击设置）")"
        if gestureService.isRunning {
            engineItem?.title = "手势引擎：运行中（\(gestureService.deviceCount) 个触控板）"
        } else {
            engineItem?.title = "手势引擎：未运行"
        }
    }

    @objc private func openSwitcher() {
        onOpenSwitcher()
    }

    @objc private func openSettings() {
        onOpenSettings(nil)
    }

    @objc private func openPermissions() {
        onOpenSettings(.permissions)
    }

    @objc private func restartGestureEngine() {
        onRestartGestureEngine()
    }
}
