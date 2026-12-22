import Foundation
import AltSwitchCore

/// Reads system trackpad gesture preferences to warn when macOS is likely to claim the same swipe.
enum SystemGestureDetector {
    static func conflictNotes(for bindings: [GestureBinding]) -> [String] {
        let hasVerticalBinding = bindings.contains {
            $0.isEnabled && (3...4).contains($0.fingerCount) && $0.direction.isVertical
        }
        guard hasVerticalBinding else { return [] }

        var notes: [String] = []
        let threeFinger = intPreference("TrackpadThreeFingerVertSwipeGesture", domain: "com.apple.AppleMultitouchTrackpad")
        let fourFinger = intPreference("TrackpadFourFingerVertSwipeGesture", domain: "com.apple.AppleMultitouchTrackpad")
        let missionControl = intPreference("showMissionControlGestureEnabled", domain: "com.apple.dock")
        let appExpose = intPreference("showAppExposeGestureEnabled", domain: "com.apple.dock")

        if let threeFinger, threeFinger != 0 {
            notes.append("系统“三指上下滑”手势处于开启状态")
        }
        if let fourFinger, fourFinger != 0 {
            notes.append("系统“四指上下滑”手势处于开启状态")
        }
        if missionControl == 1 || appExpose == 1 {
            var names: [String] = []
            if missionControl == 1 { names.append("调度中心") }
            if appExpose == 1 { names.append("App Exposé") }
            notes.append("系统“\(names.joined(separator: " / "))”触控板手势处于开启状态")
        }
        return notes
    }

    private static func intPreference(_ key: String, domain: String) -> Int? {
        guard let value = CFPreferencesCopyAppValue(key as CFString, domain as CFString) else {
            return nil
        }
        return (value as? NSNumber)?.intValue
    }
}
