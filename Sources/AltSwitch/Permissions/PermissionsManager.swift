import AppKit
import ApplicationServices

enum PermissionsManager {
    static var isAccessibilityTrusted: Bool {
        AXIsProcessTrusted()
    }

    /// Shows the system "wants to control this computer" prompt once per process when not trusted.
    @discardableResult
    static func promptAccessibilityIfNeeded() -> Bool {
        if AXIsProcessTrusted() {
            return true
        }
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [key: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    static func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Screen Recording is only required for the live window thumbnail switcher mode.
    static var isScreenRecordingGranted: Bool {
        WindowThumbnailProvider.hasScreenRecordingPermission
    }

    @discardableResult
    static func requestScreenRecordingIfNeeded() -> Bool {
        if isScreenRecordingGranted {
            return true
        }
        return WindowThumbnailProvider.requestScreenRecordingPermission()
    }

    static func openScreenRecordingSettings() {
        WindowThumbnailProvider.openScreenRecordingSettings()
    }
}
