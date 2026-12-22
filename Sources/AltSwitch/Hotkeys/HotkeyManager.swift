import AppKit
import Carbon.HIToolbox
import AltSwitchCore

/// Registers the global switcher hotkey (default ⌥Tab) through Carbon hot keys.
final class HotkeyManager {
    var onPressed: (() -> Void)?

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var currentConfig: HotkeyConfig?

    private static let signature: OSType = 0x41535748 // 'ASWH'
    private static let hotKeyID: UInt32 = 1

    init() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let userData = Unmanaged.passUnretained(self).toOpaque()
        let status = InstallEventHandler(
            GetEventDispatcherTarget(),
            { _, _, userData -> OSStatus in
                guard let userData else { return OSStatus(eventNotHandledErr) }
                let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                DispatchQueue.main.async {
                    manager.onPressed?()
                }
                return noErr
            },
            1,
            &eventType,
            userData,
            &handlerRef
        )
        if status != noErr {
            AppLog.hotkey.error("InstallEventHandler failed: \(status)")
        }
    }

    deinit {
        unregister()
        if let handlerRef {
            RemoveEventHandler(handlerRef)
        }
    }

    /// Returns true when the hotkey was registered successfully.
    @discardableResult
    func register(_ config: HotkeyConfig) -> Bool {
        unregister()
        var reference: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: Self.signature, id: Self.hotKeyID)
        let status = RegisterEventHotKey(
            config.keyCode,
            config.modifiers.rawValue,
            hotKeyID,
            GetEventDispatcherTarget(),
            0,
            &reference
        )
        guard status == noErr, let reference else {
            AppLog.hotkey.error("RegisterEventHotKey failed for \(config.displayString, privacy: .public): \(status)")
            return false
        }
        hotKeyRef = reference
        currentConfig = config
        AppLog.hotkey.info("registered hotkey \(config.displayString, privacy: .public)")
        return true
    }

    func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
        hotKeyRef = nil
        currentConfig = nil
    }

    var isRegistered: Bool {
        hotKeyRef != nil
    }

    var registeredConfig: HotkeyConfig? {
        currentConfig
    }
}
