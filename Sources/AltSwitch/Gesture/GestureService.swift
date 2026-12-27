import AppKit
import Combine
import AltSwitchCore

/// Structured description of the most recent match so it can be re-localized when the language changes.
private enum LastGestureMatch {
    case none
    case action(fingerCount: Int, direction: SwipeDirection, action: GestureAction)
    case liveSwitch(fingerCount: Int)

    var description: String {
        switch self {
        case .none:
            return L10n.t("gesture.lastMatch.none")
        case .action(let fingerCount, let direction, let action):
            return L10n.t("gesture.lastMatch.action", String(fingerCount), direction.displayName, action.displayName)
        case .liveSwitch(let fingerCount):
            return L10n.t("gesture.lastMatch.swipe", String(fingerCount))
        }
    }
}

/// Bridges raw trackpad frames to one-shot action recognizers and the continuous swipe-switcher recognizer.
final class GestureService: ObservableObject {
    @Published private(set) var isRunning = false
    @Published private(set) var deviceCount = 0
    @Published private(set) var lastError: String?
    @Published private(set) var activeFingerCount = 0
    @Published private var lastMatch: LastGestureMatch = .none

    var onAction: ((GestureAction, GestureBinding) -> Void)?
    var onSwipeBegan: ((GestureBinding) -> Void)?
    var onSwipeStep: ((Int) -> Void)?
    var onSwipeEnded: ((Int) -> Void)?

    var lastMatchDescription: String {
        lastMatch.description
    }

    private let monitor: MultitouchMonitor
    private let systemSuppressor: SystemGestureSuppressor
    private var actionRecognizers: [Int: GestureRecognizer] = [:]
    private var swipeRecognizers: [Int: SwipeSwitcherRecognizer] = [:]
    private var bindings: [GestureBinding]
    private var effectiveActionBindings: [GestureBinding] = []
    private var effectiveSwipeBindings: [GestureBinding] = []

    init(bindings: [GestureBinding] = GestureBinding.defaults) {
        self.bindings = bindings
        self.systemSuppressor = SystemGestureSuppressor(bindings: bindings)
        // 原始触控帧以 inline 方式先更新吞事件状态，再切回主线程做识别，
        // 保证系统合成的滚动事件到达事件 Tap 时已经处于“接管中”。
        self.monitor = MultitouchMonitor(delivery: .inline)
        rebuildEffectiveBindings()
        monitor.onFrame = { [weak self] frame in
            guard let self else { return }
            let activeCount = frame.touches.reduce(into: 0) { count, touch in
                if touch.isTouching { count += 1 }
            }
            self.systemSuppressor.updateTouches(activeTouches: activeCount)
            DispatchQueue.main.async { [weak self] in
                self?.handle(frame)
            }
        }
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(systemWillSleep), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(systemDidWake), name: NSWorkspace.didWakeNotification, object: nil)
    }

    deinit {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        monitor.stop()
    }

    func updateBindings(_ newBindings: [GestureBinding]) {
        bindings = newBindings
        systemSuppressor.updateBindings(newBindings)
        rebuildEffectiveBindings()
    }

    /// 辅助功能权限稍后授予时，补建用于吞事件的事件 Tap。
    func refreshSystemEventSuppression() {
        guard isRunning, !systemSuppressor.isActive else { return }
        _ = systemSuppressor.start()
    }

    var isSystemEventSuppressionActive: Bool {
        systemSuppressor.isActive
    }

    func start() {
        guard !isRunning else { return }
        lastError = nil
        do {
            let count = try monitor.start()
            deviceCount = count
            isRunning = true
            let suppression = systemSuppressor.start()
            AppLog.gestures.info("gesture engine started with \(count, privacy: .public) trackpad device(s), systemEventSuppression=\(suppression, privacy: .public)")
        } catch {
            deviceCount = 0
            isRunning = false
            lastError = error.localizedDescription
            AppLog.gestures.error("gesture engine failed to start: \(error.localizedDescription, privacy: .public)")
        }
    }

    func stop() {
        guard isRunning else { return }
        monitor.stop()
        systemSuppressor.stop()
        isRunning = false
        deviceCount = 0
        activeFingerCount = 0
        actionRecognizers.removeAll()
        swipeRecognizers.removeAll()
        AppLog.gestures.info("gesture engine stopped")
    }

    @objc private func systemWillSleep() {
        stop()
    }

    @objc private func systemDidWake() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.start()
        }
    }

    // MARK: - Binding routing

    /// Enabled one-shot actions and enabled continuous horizontal switchers.
    /// A horizontal switcher claims left/right for its finger count, so horizontal action
    /// bindings on the same finger count are excluded from the one-shot recognizer.
    private func rebuildEffectiveBindings() {
        let enabled = bindings.filter(\.isEnabled)
        let switchers = enabled.filter { $0.mode == .swipeSwitcher }
        let claimedFingers = Set(switchers.map(\.fingerCount))
        let actions = enabled.filter { binding in
            guard binding.mode == .action else { return false }
            if binding.direction.isVertical { return true }
            return !claimedFingers.contains(binding.fingerCount)
        }
        effectiveSwipeBindings = switchers
        effectiveActionBindings = actions
        for recognizer in actionRecognizers.values {
            recognizer.bindings = actions
        }
        for recognizer in swipeRecognizers.values {
            recognizer.bindings = switchers
        }
    }

    // MARK: - Frame handling

    private func handle(_ frame: TouchFrame) {
        let actionRecognizer: GestureRecognizer
        if let existing = actionRecognizers[frame.deviceIndex] {
            actionRecognizer = existing
        } else {
            let created = GestureRecognizer(bindings: effectiveActionBindings)
            actionRecognizers[frame.deviceIndex] = created
            actionRecognizer = created
        }

        let swipeRecognizer: SwipeSwitcherRecognizer
        if let existing = swipeRecognizers[frame.deviceIndex] {
            swipeRecognizer = existing
        } else {
            let created = SwipeSwitcherRecognizer(bindings: effectiveSwipeBindings)
            swipeRecognizers[frame.deviceIndex] = created
            swipeRecognizer = created
            AppLog.gestures.info("receiving raw touch frames from device \(frame.deviceIndex, privacy: .public)")
        }

        let activeCount = frame.touches.filter(\.isTouching).count
        if activeFingerCount != activeCount {
            activeFingerCount = activeCount
        }

        if let match = actionRecognizer.process(touches: frame.touches, timestamp: frame.timestamp),
           let binding = effectiveActionBindings.first(where: { $0.id == match.bindingID }) {
            lastMatch = .action(fingerCount: match.fingerCount, direction: match.direction, action: match.action)
            AppLog.gestures.info("recognized gesture: \(self.lastMatchDescription, privacy: .public)")
            onAction?(binding.action, binding)
        }

        let events = swipeRecognizer.process(touches: frame.touches, timestamp: frame.timestamp)
        for event in events {
            switch event {
            case .began(let bindingID, let fingerCount):
                guard let binding = effectiveSwipeBindings.first(where: { $0.id == bindingID }) else { continue }
                lastMatch = .liveSwitch(fingerCount: fingerCount)
                AppLog.gestures.info("recognized gesture: \(self.lastMatchDescription, privacy: .public)")
                onSwipeBegan?(binding)
            case .stepped(let steps):
                onSwipeStep?(steps)
            case .ended(let steps):
                onSwipeEnded?(steps)
            }
        }
    }
}
