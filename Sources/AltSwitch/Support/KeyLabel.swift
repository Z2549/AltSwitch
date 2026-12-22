import AppKit
import AltSwitchCore

enum KeyLabel {
    static func modifiers(from flags: NSEvent.ModifierFlags) -> HotkeyModifiers {
        var result: HotkeyModifiers = []
        if flags.contains(.command) { result.insert(.command) }
        if flags.contains(.shift) { result.insert(.shift) }
        if flags.contains(.option) { result.insert(.option) }
        if flags.contains(.control) { result.insert(.control) }
        return result
    }

    static func label(for event: NSEvent) -> String {
        let keyCode = Int(event.keyCode)
        if let special = specialKeys[keyCode] {
            return special
        }
        if let characters = event.charactersIgnoringModifiers, !characters.isEmpty {
            let trimmed = characters.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                return specialKeys[keyCode] ?? "Key\(keyCode)"
            }
            return trimmed.uppercased()
        }
        return "Key\(keyCode)"
    }

    private static let specialKeys: [Int: String] = [
        36: "↩",
        48: "Tab",
        49: "Space",
        51: "⌫",
        53: "Esc",
        71: "⌧",
        76: "⌤",
        115: "Home",
        116: "Page Up",
        117: "⌦",
        119: "End",
        121: "Page Down",
        123: "←",
        124: "→",
        125: "↓",
        126: "↑",
        122: "F1",
        120: "F2",
        99: "F3",
        118: "F4",
        96: "F5",
        97: "F6",
        98: "F7",
        100: "F8",
        101: "F9",
        109: "F10",
        103: "F11",
        111: "F12",
    ]
}
