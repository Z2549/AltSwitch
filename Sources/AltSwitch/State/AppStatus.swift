import AppKit
import Combine
import AltSwitchCore

enum SettingsTab: String, CaseIterable, Identifiable {
    case general
    case appearance
    case gestures
    case permissions

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return L10n.t("tab.general")
        case .appearance: return L10n.t("tab.appearance")
        case .gestures: return L10n.t("tab.gestures")
        case .permissions: return L10n.t("tab.permissions")
        }
    }
}

/// Observable app-level state shared by the settings window and the app delegate.
final class AppStatus: ObservableObject {
    @Published var accessibilityTrusted: Bool = PermissionsManager.isAccessibilityTrusted
    @Published var screenRecordingGranted: Bool = PermissionsManager.isScreenRecordingGranted
    @Published var hotkeyRegistered: Bool = false
    @Published var hotkeyError: String?
    @Published var selectedTab: SettingsTab = .general
    @Published var isRecordingHotkey: Bool = false
    @Published var hotkeyRecordingMessage: String?
}
