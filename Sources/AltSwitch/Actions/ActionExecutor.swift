import AppKit
import AltSwitchCore

/// Maps gesture actions to window/system operations and provides HUD feedback.
final class ActionExecutor {
    var onOpenSwitcher: (() -> Void)?

    private let windowManager: WindowManager

    init(windowManager: WindowManager) {
        self.windowManager = windowManager
    }

    func perform(_ action: GestureAction) {
        if Thread.isMainThread {
            execute(action)
        } else {
            DispatchQueue.main.async { [weak self] in
                self?.execute(action)
            }
        }
    }

    private func execute(_ action: GestureAction) {
        switch action {
        case .minimizeWindow:
            guard PermissionsManager.isAccessibilityTrusted else {
                FeedbackHUD.shared.show("需要辅助功能权限才能最小化窗口", symbolName: "exclamationmark.triangle.fill", duration: 2.2)
                return
            }
            let result = windowManager.minimizeFrontWindow()
            FeedbackHUD.shared.show(
                result.message,
                symbolName: result.success ? "minus.square.fill" : "exclamationmark.triangle.fill"
            )

        case .missionControl:
            SystemUIActions.missionControl()

        case .appExpose:
            SystemUIActions.appExpose()

        case .showDesktop:
            SystemUIActions.showDesktop()

        case .openSwitcher:
            guard PermissionsManager.isAccessibilityTrusted else {
                FeedbackHUD.shared.show("需要辅助功能权限才能切换窗口", symbolName: "exclamationmark.triangle.fill", duration: 2.2)
                return
            }
            onOpenSwitcher?()

        case .nextWindow:
            performWindowSwitch(step: 1)

        case .previousWindow:
            performWindowSwitch(step: -1)
        }
    }

    private func performWindowSwitch(step: Int) {
        guard PermissionsManager.isAccessibilityTrusted else {
            FeedbackHUD.shared.show("需要辅助功能权限才能切换窗口", symbolName: "exclamationmark.triangle.fill", duration: 2.2)
            return
        }
        if !windowManager.switchWindow(step: step) {
            FeedbackHUD.shared.show("没有可切换的窗口", symbolName: "exclamationmark.triangle.fill")
        }
    }
}
