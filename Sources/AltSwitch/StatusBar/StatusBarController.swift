import AppKit
import Combine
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
    private var settingsItem: NSMenuItem?
    private var restartItem: NSMenuItem?
    private var permissionItem: NSMenuItem?
    private var engineItem: NSMenuItem?
    private var hotkeyItem: NSMenuItem?
    private var quitItem: NSMenuItem?
    private var cancellables = Set<AnyCancellable>()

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
            button.toolTip = L10n.t("statusbar.tooltip")
        }

        let menu = NSMenu()
        menu.delegate = self

        let switchItem = NSMenuItem(title: L10n.t("menu.switchWindow"), action: #selector(openSwitcher), keyEquivalent: "")
        switchItem.target = self
        menu.addItem(switchItem)
        switcherItem = switchItem

        let settingsItem = NSMenuItem(title: L10n.t("menu.settings"), action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)
        self.settingsItem = settingsItem

        let restartItem = NSMenuItem(title: L10n.t("menu.restartGestureEngine"), action: #selector(restartGestureEngine), keyEquivalent: "")
        restartItem.target = self
        menu.addItem(restartItem)
        self.restartItem = restartItem

        menu.addItem(.separator())

        let hotkeyItem = NSMenuItem(title: L10n.t("menu.hotkey"), action: nil, keyEquivalent: "")
        hotkeyItem.isEnabled = false
        menu.addItem(hotkeyItem)
        self.hotkeyItem = hotkeyItem

        let permissionItem = NSMenuItem(title: L10n.t("menu.accessibility"), action: #selector(openPermissions), keyEquivalent: "")
        permissionItem.target = self
        menu.addItem(permissionItem)
        self.permissionItem = permissionItem

        let engineItem = NSMenuItem(title: L10n.t("menu.gestureEngine"), action: nil, keyEquivalent: "")
        engineItem.isEnabled = false
        menu.addItem(engineItem)
        self.engineItem = engineItem

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: L10n.t("menu.quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quitItem.target = NSApp
        menu.addItem(quitItem)
        self.quitItem = quitItem

        statusItem.menu = menu

        configStore.$config
            .map(\.language)
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] language in
                L10n.language = language
                DispatchQueue.main.async {
                    self?.applyLocalizedTitles()
                }
            }
            .store(in: &cancellables)
    }

    private func applyLocalizedTitles() {
        statusItem.button?.toolTip = L10n.t("statusbar.tooltip")
        switcherItem?.title = L10n.t("menu.switchWindow")
        settingsItem?.title = L10n.t("menu.settings")
        restartItem?.title = L10n.t("menu.restartGestureEngine")
        hotkeyItem?.title = L10n.t("menu.hotkey")
        permissionItem?.title = L10n.t("menu.accessibility")
        engineItem?.title = L10n.t("menu.gestureEngine")
        quitItem?.title = L10n.t("menu.quit")
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        applyLocalizedTitles()
        let hotkey = configStore.config.hotkey.displayString
        switcherItem?.title = L10n.t("menu.switchWindowWithHotkey", hotkey)
        hotkeyItem?.title = L10n.t(
            "menu.hotkeyWithValue",
            hotkey,
            status.hotkeyRegistered ? L10n.t("status.active") : L10n.t("status.inactive")
        )
        permissionItem?.title = status.accessibilityTrusted
            ? L10n.t("menu.accessibilityGranted")
            : L10n.t("menu.accessibilityDenied")
        if gestureService.isRunning {
            engineItem?.title = L10n.count(gestureService.deviceCount, key: "menu.gestureEngineRunning")
        } else {
            engineItem?.title = L10n.t("menu.gestureEngineStopped")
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
