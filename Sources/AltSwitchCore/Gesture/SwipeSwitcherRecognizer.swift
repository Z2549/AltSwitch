import Foundation

public enum SwipeSwitcherEvent: Equatable {
    /// Horizontal movement passed the activation threshold; the switcher should open.
    case began(bindingID: UUID, fingerCount: Int)
    /// Cumulative selection offset relative to the initial selection (+ = fingers moved right).
    case stepped(steps: Int)
    /// All fingers lifted; the caller should commit the current selection.
    case ended(steps: Int)
}

/// Continuous horizontal swipe recognizer used by the "follow the fingers" switcher gesture.
///
/// Lifecycle: idle -> candidate (fingers down) -> active (switcher visible) -> ended on all fingers up
/// -> cooldown. Only events are returned from `process`, which makes the state machine easy to test.
public final class SwipeSwitcherRecognizer {
    public static let axisDominanceRatio = 1.5

    public var bindings: [GestureBinding]

    private enum Phase {
        case idle
        case candidate(fingers: Int, bindingID: UUID, startX: Double, startY: Double, startTime: TimeInterval)
        case active(
            fingers: Int,
            startX: Double,
            activationDx: Double,
            stepDistance: Double,
            cooldown: Double,
            steps: Int,
            ending: Bool
        )
        case cooldown(rearmAt: TimeInterval)
        case blockedUntilLift
    }

    private var phase: Phase = .idle
    public private(set) var isActive = false
    public private(set) var currentSteps = 0

    public init(bindings: [GestureBinding] = []) {
        self.bindings = bindings
    }

    public func reset() {
        phase = .idle
        isActive = false
        currentSteps = 0
    }

    public func process(touches: [TouchPoint], timestamp: TimeInterval) -> [SwipeSwitcherEvent] {
        let activeTouches = touches.filter(\.isTouching)
        let count = activeTouches.count

        switch phase {
        case .blockedUntilLift:
            if count == 0 {
                phase = .idle
            }
            return []

        case .cooldown(let rearmAt):
            if count == 0 && timestamp >= rearmAt {
                phase = .idle
            }
            return []

        case .idle:
            guard let binding = binding(forFingerCount: count) else { return [] }
            let centroid = Self.centroid(of: activeTouches)
            phase = .candidate(
                fingers: count,
                bindingID: binding.id,
                startX: centroid.x,
                startY: centroid.y,
                startTime: timestamp
            )
            return []

        case .candidate(let fingers, let bindingID, let startX, let startY, let startTime):
            if count == 0 {
                phase = .idle
                return []
            }
            guard let binding = bindings.first(where: {
                $0.id == bindingID && $0.isEnabled && $0.mode == .swipeSwitcher
            }) else {
                phase = .blockedUntilLift
                return []
            }
            if count != fingers {
                if let newBinding = self.binding(forFingerCount: count) {
                    let centroid = Self.centroid(of: activeTouches)
                    phase = .candidate(
                        fingers: count,
                        bindingID: newBinding.id,
                        startX: centroid.x,
                        startY: centroid.y,
                        startTime: timestamp
                    )
                } else {
                    phase = .blockedUntilLift
                }
                return []
            }

            let centroid = Self.centroid(of: activeTouches)
            let dx = centroid.x - startX
            let dy = centroid.y - startY
            let absX = abs(dx)
            let absY = abs(dy)

            // If the swipe is clearly vertical, let the one-shot vertical recognizer own it.
            if absY > max(absX, binding.distanceThreshold) * 1.2 {
                phase = .blockedUntilLift
                return []
            }
            guard absX >= absY * Self.axisDominanceRatio, absX >= binding.distanceThreshold else {
                return []
            }
            let elapsed = max(timestamp - startTime, 0.001)
            if binding.minimumVelocity > 0 && absX / elapsed < binding.minimumVelocity {
                return []
            }

            let stepDistance = max(binding.stepDistance, 0.001)
            phase = .active(
                fingers: fingers,
                startX: startX,
                activationDx: dx,
                stepDistance: stepDistance,
                cooldown: binding.cooldown,
                steps: 0,
                ending: false
            )
            isActive = true
            currentSteps = 0
            return [.began(bindingID: bindingID, fingerCount: fingers)]

        case .active(let fingers, let startX, let activationDx, let stepDistance, let cooldown, let steps, let ending):
            if count == 0 {
                phase = .cooldown(rearmAt: timestamp + cooldown)
                isActive = false
                return [.ended(steps: steps)]
            }
            if ending {
                // One or more fingers lifted while others are still down; freeze selection
                // until every finger is up so staggered releases still commit cleanly.
                return []
            }
            if count != fingers {
                phase = .active(
                    fingers: fingers,
                    startX: startX,
                    activationDx: activationDx,
                    stepDistance: stepDistance,
                    cooldown: cooldown,
                    steps: steps,
                    ending: true
                )
                return []
            }

            let centroid = Self.centroid(of: activeTouches)
            let dx = centroid.x - startX
            let newSteps = Int((dx - activationDx) / stepDistance)
            guard newSteps != steps else { return [] }
            phase = .active(
                fingers: fingers,
                startX: startX,
                activationDx: activationDx,
                stepDistance: stepDistance,
                cooldown: cooldown,
                steps: newSteps,
                ending: false
            )
            currentSteps = newSteps
            return [.stepped(steps: newSteps)]
        }
    }

    private func binding(forFingerCount count: Int) -> GestureBinding? {
        guard count >= GestureRecognizer.supportedFingerCounts.lowerBound,
              count <= GestureRecognizer.supportedFingerCounts.upperBound else {
            return nil
        }
        return bindings.first { $0.isEnabled && $0.mode == .swipeSwitcher && $0.fingerCount == count }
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
