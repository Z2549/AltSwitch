import Foundation
import OSLog

enum AppLog {
    static let lifecycle = Logger(subsystem: "com.altswitch.mac", category: "lifecycle")
    static let windows = Logger(subsystem: "com.altswitch.mac", category: "windows")
    static let gestures = Logger(subsystem: "com.altswitch.mac", category: "gestures")
    static let hotkey = Logger(subsystem: "com.altswitch.mac", category: "hotkey")
    static let switcher = Logger(subsystem: "com.altswitch.mac", category: "switcher")
    static let actions = Logger(subsystem: "com.altswitch.mac", category: "actions")
    static let thumbnails = Logger(subsystem: "com.altswitch.mac", category: "thumbnails")
}
