import AppKit
import Combine
import AltSwitchCore

/// Captures the next key combination through a local NSEvent monitor while the settings window is active.
/// The global Carbon hotkey is unregistered during recording, so even the current shortcut can be re-recorded.
final class HotkeyRecorder: ObservableObject {
    private var monitor: Any?

    var onCapture: ((HotkeyConfig) -> Void)?
    var onCancel: (() -> Void)?
    var onInvalid: (() -> Void)?

    func start() {
        stop()
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard let self else { return event }
            let modifiers = KeyLabel.modifiers(from: event.modifierFlags)
            if event.keyCode == 53 && modifiers.isEmpty {
                self.onCancel?()
                return nil
            }
            guard modifiers.hasNonShiftModifier else {
                NSSound.beep()
                self.onInvalid?()
                return nil
            }
            self.onCapture?(
                HotkeyConfig(
                    keyCode: UInt32(event.keyCode),
                    keyLabel: KeyLabel.label(for: event),
                    modifiers: modifiers
                )
            )
            return nil
        }
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
    }

    deinit {
        stop()
    }
}
