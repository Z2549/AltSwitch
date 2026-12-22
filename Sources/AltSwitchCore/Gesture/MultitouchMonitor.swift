import CMultitouch
import Foundation

public struct TouchFrame: Equatable {
    public let deviceIndex: Int
    public let touches: [TouchPoint]
    public let timestamp: Double
    public let rawFrame: Int
}

public enum MultitouchError: Error, LocalizedError {
    case startFailed(String)

    public var errorDescription: String? {
        switch self {
        case .startFailed(let message):
            return message.isEmpty ? L10n.t("multitouch.startFailed") : message
        }
    }
}

/// Thin Swift wrapper over the private MultitouchSupport.framework (loaded via dlopen).
public final class MultitouchMonitor {
    public enum Delivery {
        /// Hops to the main queue, suitable for UI and AppKit callers.
        case mainQueue
        /// Calls the handler synchronously on the MultitouchSupport callback thread.
        case inline
    }

    public var onFrame: ((TouchFrame) -> Void)?
    public var onError: ((String) -> Void)?

    public private(set) var isRunning = false
    public private(set) var deviceCount = 0

    private let delivery: Delivery

    public init(delivery: Delivery = .mainQueue) {
        self.delivery = delivery
    }

    deinit {
        if isRunning {
            as_mt_stop()
        }
    }

    public static var isAvailable: Bool {
        as_mt_is_available()
    }

    public static var lastError: String {
        String(cString: as_mt_last_error())
    }

    /// Starts listening. Returns the number of trackpad devices started.
    @discardableResult
    public func start() throws -> Int {
        if isRunning {
            return deviceCount
        }
        let context = Unmanaged.passUnretained(self).toOpaque()
        let started = as_mt_start({ context, deviceIndex, touches, count, timestamp, frame in
            guard let context, let touches, count > 0 else { return }
            let monitor = Unmanaged<MultitouchMonitor>.fromOpaque(context).takeUnretainedValue()
            monitor.receive(deviceIndex: deviceIndex, touches: touches, count: Int(count), timestamp: timestamp, frame: frame)
        }, context)
        guard started > 0 else {
            let message = String(cString: as_mt_last_error())
            throw MultitouchError.startFailed(message)
        }
        deviceCount = Int(started)
        isRunning = true
        return deviceCount
    }

    public func stop() {
        guard isRunning else { return }
        isRunning = false
        as_mt_stop()
    }

    private func receive(
        deviceIndex: Int32,
        touches: UnsafePointer<ASMTTouch>,
        count: Int,
        timestamp: Double,
        frame: Int32
    ) {
        var points: [TouchPoint] = []
        points.reserveCapacity(count)
        for index in 0..<count {
            let touch = touches[index]
            points.append(
                TouchPoint(
                    identifier: Int(touch.identifier),
                    state: Int(touch.state),
                    x: Double(touch.normalized.position.x),
                    y: Double(touch.normalized.position.y),
                    velocityX: Double(touch.normalized.velocity.x),
                    velocityY: Double(touch.normalized.velocity.y)
                )
            )
        }
        let touchFrame = TouchFrame(
            deviceIndex: Int(deviceIndex),
            touches: points,
            timestamp: timestamp,
            rawFrame: Int(frame)
        )
        switch delivery {
        case .mainQueue:
            if Thread.isMainThread {
                onFrame?(touchFrame)
            } else {
                DispatchQueue.main.async { [weak self] in
                    self?.onFrame?(touchFrame)
                }
            }
        case .inline:
            onFrame?(touchFrame)
        }
    }
}
