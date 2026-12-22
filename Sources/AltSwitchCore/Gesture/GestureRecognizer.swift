import Foundation

/// One raw contact point from the trackpad, in palm-normalized coordinates.
/// `y` grows towards the top edge of the trackpad (physical up).
public struct TouchPoint: Equatable {
    public let identifier: Int
    /// MultitouchSupport state. 3 = make touch, 4 = touching, 5 = break touch.
    public let state: Int
    public let x: Double
    public let y: Double
    public let velocityX: Double
    public let velocityY: Double

    public init(
        identifier: Int,
        state: Int,
        x: Double,
        y: Double,
        velocityX: Double = 0,
        velocityY: Double = 0
    ) {
        self.identifier = identifier
        self.state = state
        self.x = x
        self.y = y
        self.velocityX = velocityX
        self.velocityY = velocityY
    }

    public var isTouching: Bool {
        state == 3 || state == 4
    }
}

public struct GestureMatch: Equatable {
    public let bindingID: UUID
    public let action: GestureAction
    public let fingerCount: Int
    public let direction: SwipeDirection
    public let displacement: Double
    public let timestamp: TimeInterval
}

/// Pure state machine that turns raw touch frames into one-shot swipe matches.
///
/// States: idle -> tracking -> fired -> (all fingers lifted + cooldown elapsed) -> idle.
/// A single-trackpad recognizer; callers with multiple devices create one per device.
public final class GestureRecognizer {
    public static let supportedFingerCounts = 3...5
    public static let axisDominanceRatio = 1.5
    private static let maxAttemptDuration: TimeInterval = 2.0

    public var bindings: [GestureBinding]

    private enum Phase {
        case idle
        case tracking(fingers: Int, startX: Double, startY: Double, startTime: TimeInterval, lastCentroidX: Double, lastCentroidY: Double)
        case fired(fingers: Int, rearmAt: TimeInterval)
    }

    private var phase: Phase = .idle

    // Debug/status values, also useful for the probe and tests.
    public private(set) var activeFingerCount: Int = 0
    public private(set) var deltaX: Double = 0
    public private(set) var deltaY: Double = 0

    public init(bindings: [GestureBinding] = GestureBinding.defaults) {
        self.bindings = bindings
    }

    public func reset() {
        phase = .idle
        activeFingerCount = 0
        deltaX = 0
        deltaY = 0
    }

    /// Feeds one frame. Returns a match only on the exact frame that triggers a gesture.
    public func process(touches: [TouchPoint], timestamp: TimeInterval) -> GestureMatch? {
        let active = touches.filter { $0.isTouching }
        activeFingerCount = active.count

        switch phase {
        case .fired(let fingers, let rearmAt):
            if active.isEmpty && timestamp >= rearmAt {
                phase = .idle
                resetDelta()
                return nil
            }
            _ = fingers
            resetDelta()
            return nil

        case .idle:
            guard let fingers = fingerCountForNewAttempt(active.count) else {
                resetDelta()
                return nil
            }
            let centroid = Self.centroid(of: active)
            phase = .tracking(
                fingers: fingers,
                startX: centroid.x,
                startY: centroid.y,
                startTime: timestamp,
                lastCentroidX: centroid.x,
                lastCentroidY: centroid.y
            )
            resetDelta()
            return nil

        case .tracking(let fingers, let startX, let startY, let startTime, _, _):
            if active.isEmpty {
                phase = .idle
                resetDelta()
                return nil
            }
            let centroid = Self.centroid(of: active)
            if active.count != fingers {
                // The finger count changed mid-swipe (e.g. 3 -> 4). Restart from here
                // with the new count so only a stable gesture can fire.
                if let newFingers = fingerCountForNewAttempt(active.count) {
                    phase = .tracking(
                        fingers: newFingers,
                        startX: centroid.x,
                        startY: centroid.y,
                        startTime: timestamp,
                        lastCentroidX: centroid.x,
                        lastCentroidY: centroid.y
                    )
                } else {
                    phase = .idle
                }
                resetDelta()
                return nil
            }

            let dx = centroid.x - startX
            let dy = centroid.y - startY
            deltaX = dx
            deltaY = dy

            let elapsed = max(timestamp - startTime, 0.001)
            let absX = abs(dx)
            let absY = abs(dy)
            let isVertical = absY >= absX
            let alongAxis = isVertical ? absY : absX
            let crossAxis = isVertical ? absX : absY
            let direction: SwipeDirection = isVertical ? (dy >= 0 ? .up : .down) : (dx >= 0 ? .right : .left)

            // Give up on stale attempts that never reached a threshold, so resting
            // fingers cannot accumulate drift forever.
            if elapsed > Self.maxAttemptDuration && alongAxis < minimumThreshold(for: fingers, direction: direction) {
                phase = .tracking(
                    fingers: fingers,
                    startX: centroid.x,
                    startY: centroid.y,
                    startTime: timestamp,
                    lastCentroidX: centroid.x,
                    lastCentroidY: centroid.y
                )
                resetDelta()
                return nil
            }

            guard alongAxis >= crossAxis * Self.axisDominanceRatio else {
                return nil
            }

            let velocity = alongAxis / elapsed
            for binding in bindings where binding.isEnabled
                && binding.fingerCount == fingers
                && binding.direction == direction {
                guard alongAxis >= binding.distanceThreshold else { continue }
                if binding.minimumVelocity > 0 && velocity < binding.minimumVelocity {
                    continue
                }
                phase = .fired(fingers: fingers, rearmAt: timestamp + binding.cooldown)
                return GestureMatch(
                    bindingID: binding.id,
                    action: binding.action,
                    fingerCount: fingers,
                    direction: direction,
                    displacement: alongAxis,
                    timestamp: timestamp
                )
            }
            return nil
        }
    }

    private func resetDelta() {
        deltaX = 0
        deltaY = 0
    }

    private func fingerCountForNewAttempt(_ count: Int) -> Int? {
        guard Self.supportedFingerCounts.contains(count) else { return nil }
        let hasBinding = bindings.contains { $0.isEnabled && $0.fingerCount == count }
        return hasBinding ? count : nil
    }

    private func minimumThreshold(for fingers: Int, direction: SwipeDirection) -> Double {
        bindings
            .filter { $0.isEnabled && $0.fingerCount == fingers && $0.direction == direction }
            .map(\.distanceThreshold)
            .min() ?? .greatestFiniteMagnitude
    }

    private static func centroid(of touches: [TouchPoint]) -> (x: Double, y: Double) {
        guard !touches.isEmpty else { return (0, 0) }
        var sumX = 0.0
        var sumY = 0.0
        for touch in touches {
            sumX += touch.x
            sumY += touch.y
        }
        let count = Double(touches.count)
        return (sumX / count, sumY / count)
    }
}
