import Foundation
import Testing
@testable import AltSwitchCore

@Suite("SwipeSwitcherRecognizer")
struct SwipeSwitcherRecognizerTests {
    private func touches(count: Int, x: Double = 0.5, y: Double = 0.5, state: Int = 4) -> [TouchPoint] {
        (0..<count).map { index in
            TouchPoint(identifier: index + 1, state: state, x: x + Double(index) * 0.02, y: y)
        }
    }

    private func makeBinding(
        id: UUID = UUID(),
        fingerCount: Int = 3,
        activation: Double = 0.03,
        velocity: Double = 0,
        cooldown: Double = 0.3,
        step: Double = 0.05,
        enabled: Bool = true
    ) -> GestureBinding {
        GestureBinding(
            id: id,
            isEnabled: enabled,
            mode: .swipeSwitcher,
            fingerCount: fingerCount,
            action: .openSwitcher,
            distanceThreshold: activation,
            minimumVelocity: velocity,
            cooldown: cooldown,
            stepDistance: step
        )
    }

    @Test func rightSwipeBeginsThenStepsFollowAndEndCommits() {
        let binding = makeBinding()
        let recognizer = SwipeSwitcherRecognizer(bindings: [binding])
        var t = 0.0

        #expect(recognizer.process(touches: touches(count: 3, x: 0.50), timestamp: t).isEmpty)
        #expect(!recognizer.isActive)

        // Below activation threshold.
        t += 0.01
        #expect(recognizer.process(touches: touches(count: 3, x: 0.52), timestamp: t).isEmpty)
        #expect(!recognizer.isActive)

        // dx = 0.04 -> activation (0.04 >= 0.03).
        t += 0.01
        #expect(recognizer.process(touches: touches(count: 3, x: 0.54), timestamp: t) == [
            .began(bindingID: binding.id, fingerCount: 3),
        ])
        #expect(recognizer.isActive)

        // Less than one step beyond activation: dx = 0.06 -> (0.06 - 0.04) / 0.05 = 0.4 -> 0.
        t += 0.01
        #expect(recognizer.process(touches: touches(count: 3, x: 0.58), timestamp: t).isEmpty)

        // dx = 0.10 -> 0.06 / 0.05 = 1.2 -> +1.
        t += 0.01
        #expect(recognizer.process(touches: touches(count: 3, x: 0.62), timestamp: t) == [
            .stepped(steps: 1),
        ])

        // dx = 0.15 -> 0.11 / 0.05 = 2.2 -> +2.
        t += 0.01
        #expect(recognizer.process(touches: touches(count: 3, x: 0.67), timestamp: t) == [
            .stepped(steps: 2),
        ])

        // Fingers reverse: dx = 0.13 -> 0.09 / 0.05 = 1.8 -> +1 (truncation toward zero).
        t += 0.01
        #expect(recognizer.process(touches: touches(count: 3, x: 0.63), timestamp: t) == [
            .stepped(steps: 1),
        ])

        // One finger lifts first: freeze selection, do not end yet.
        t += 0.01
        #expect(recognizer.process(touches: touches(count: 2, x: 0.60), timestamp: t).isEmpty)
        #expect(recognizer.isActive)

        // Remaining fingers lift: end with the frozen step count.
        t += 0.01
        #expect(recognizer.process(touches: touches(count: 0), timestamp: t) == [
            .ended(steps: 1),
        ])
        #expect(!recognizer.isActive)
    }

    @Test func leftSwipeProducesNegativeSteps() {
        let binding = makeBinding()
        let recognizer = SwipeSwitcherRecognizer(bindings: [binding])
        var t = 0.0

        #expect(recognizer.process(touches: touches(count: 3, x: 0.50), timestamp: t).isEmpty)
        t += 0.01
        // dx = -0.04 -> begin.
        #expect(recognizer.process(touches: touches(count: 3, x: 0.46), timestamp: t) == [
            .began(bindingID: binding.id, fingerCount: 3),
        ])
        t += 0.01
        // dx = -0.10 -> (-0.10 + 0.04) / 0.05 = -1.2 -> -1.
        #expect(recognizer.process(touches: touches(count: 3, x: 0.40), timestamp: t) == [
            .stepped(steps: -1),
        ])
        t += 0.01
        // dx = -0.16 -> (-0.16 + 0.04) / 0.05 = -2.4 -> -2.
        #expect(recognizer.process(touches: touches(count: 3, x: 0.34), timestamp: t) == [
            .stepped(steps: -2),
        ])
        t += 0.01
        #expect(recognizer.process(touches: touches(count: 0), timestamp: t) == [
            .ended(steps: -2),
        ])
    }

    @Test func verticalMovementBlocksHorizontalActivationUntilLift() {
        let binding = makeBinding()
        let recognizer = SwipeSwitcherRecognizer(bindings: [binding])
        var t = 0.0

        #expect(recognizer.process(touches: touches(count: 3, x: 0.50, y: 0.50), timestamp: t).isEmpty)
        // Clearly vertical movement takes ownership: no horizontal events even if the fingers then drift right.
        t += 0.02
        #expect(recognizer.process(touches: touches(count: 3, x: 0.50, y: 0.58), timestamp: t).isEmpty)
        t += 0.02
        #expect(recognizer.process(touches: touches(count: 3, x: 0.75, y: 0.58), timestamp: t).isEmpty)
        #expect(!recognizer.isActive)

        // Lift clears the block.
        t += 0.02
        #expect(recognizer.process(touches: touches(count: 0), timestamp: t).isEmpty)

        // A fresh horizontal swipe now works.
        t += 0.10
        #expect(recognizer.process(touches: touches(count: 3, x: 0.50, y: 0.50), timestamp: t).isEmpty)
        t += 0.02
        #expect(recognizer.process(touches: touches(count: 3, x: 0.56, y: 0.50), timestamp: t) == [
            .began(bindingID: binding.id, fingerCount: 3),
        ])
    }

    @Test func restingFingersAndLiftProduceNoEvents() {
        let binding = makeBinding()
        let recognizer = SwipeSwitcherRecognizer(bindings: [binding])
        var t = 0.0
        #expect(recognizer.process(touches: touches(count: 3, x: 0.5), timestamp: t).isEmpty)
        for _ in 0..<10 {
            t += 0.02
            #expect(recognizer.process(touches: touches(count: 3, x: 0.5), timestamp: t).isEmpty)
        }
        t += 0.02
        #expect(recognizer.process(touches: touches(count: 0), timestamp: t).isEmpty)
        #expect(!recognizer.isActive)
    }

    @Test func cooldownIgnoresNewSwipesUntilElapsedAndLifted() {
        let binding = makeBinding(cooldown: 0.3)
        let recognizer = SwipeSwitcherRecognizer(bindings: [binding])
        var t = 0.0
        #expect(recognizer.process(touches: touches(count: 3, x: 0.50), timestamp: t).isEmpty)
        t += 0.02
        #expect(recognizer.process(touches: touches(count: 3, x: 0.56), timestamp: t) == [
            .began(bindingID: binding.id, fingerCount: 3),
        ])
        t += 0.02
        #expect(recognizer.process(touches: touches(count: 0), timestamp: t) == [
            .ended(steps: 0),
        ])
        let endTime = t

        // New swipe during cooldown is ignored until fingers lift again.
        t = endTime + 0.05
        #expect(recognizer.process(touches: touches(count: 3, x: 0.50), timestamp: t).isEmpty)
        t = endTime + 0.10
        #expect(recognizer.process(touches: touches(count: 3, x: 0.65), timestamp: t).isEmpty)
        #expect(!recognizer.isActive)
        t = endTime + 0.12
        #expect(recognizer.process(touches: touches(count: 0), timestamp: t).isEmpty)

        // After cooldown all fingers are up: new gesture is accepted.
        t = endTime + 0.35
        #expect(recognizer.process(touches: touches(count: 0), timestamp: t).isEmpty)
        t += 0.02
        #expect(recognizer.process(touches: touches(count: 3, x: 0.50), timestamp: t).isEmpty)
        t += 0.02
        #expect(recognizer.process(touches: touches(count: 3, x: 0.56), timestamp: t) == [
            .began(bindingID: binding.id, fingerCount: 3),
        ])
    }

    @Test func disabledAndWrongFingerCountBindingsAreIgnored() {
        let disabled = makeBinding(enabled: false)
        let fourFinger = makeBinding(fingerCount: 4)
        let recognizer = SwipeSwitcherRecognizer(bindings: [disabled, fourFinger])
        var t = 0.0

        // 3 fingers: the only 3-finger switcher binding is disabled.
        #expect(recognizer.process(touches: touches(count: 3, x: 0.50), timestamp: t).isEmpty)
        t += 0.05
        #expect(recognizer.process(touches: touches(count: 3, x: 0.70), timestamp: t).isEmpty)
        t += 0.02
        #expect(recognizer.process(touches: touches(count: 0), timestamp: t).isEmpty)

        // 4 fingers: starts a new candidate and activates.
        t += 0.1
        #expect(recognizer.process(touches: touches(count: 4, x: 0.50), timestamp: t).isEmpty)
        t += 0.02
        #expect(recognizer.process(touches: touches(count: 4, x: 0.56), timestamp: t) == [
            .began(bindingID: fourFinger.id, fingerCount: 4),
        ])
    }

    @Test func fingerCountChangingBeforeActivationRestartsCandidate() {
        let three = makeBinding(fingerCount: 3)
        let four = makeBinding(fingerCount: 4, step: 0.04)
        let recognizer = SwipeSwitcherRecognizer(bindings: [three, four])
        var t = 0.0

        #expect(recognizer.process(touches: touches(count: 3, x: 0.50), timestamp: t).isEmpty)
        t += 0.02
        #expect(recognizer.process(touches: touches(count: 3, x: 0.56), timestamp: t) == [
            .began(bindingID: three.id, fingerCount: 3),
        ])
        t += 0.02
        // A fourth finger lands mid-swipe: selection freezes, does not switch binding.
        #expect(recognizer.process(touches: touches(count: 4, x: 0.70), timestamp: t).isEmpty)
        t += 0.02
        #expect(recognizer.process(touches: touches(count: 0), timestamp: t) == [
            .ended(steps: 0),
        ])

        // Candidate restart before activation: 3 fingers then 4 fingers before threshold.
        t += 0.5
        #expect(recognizer.process(touches: touches(count: 0), timestamp: t).isEmpty)
        t += 0.01
        #expect(recognizer.process(touches: touches(count: 3, x: 0.50), timestamp: t).isEmpty)
        t += 0.02
        #expect(recognizer.process(touches: touches(count: 4, x: 0.50), timestamp: t).isEmpty)
        t += 0.02
        #expect(recognizer.process(touches: touches(count: 4, x: 0.56), timestamp: t) == [
            .began(bindingID: four.id, fingerCount: 4),
        ])
    }

    @Test func minimumVelocityGatesActivation() {
        let binding = makeBinding(velocity: 0.5)
        let recognizer = SwipeSwitcherRecognizer(bindings: [binding])
        var t = 0.0
        #expect(recognizer.process(touches: touches(count: 3, x: 0.50), timestamp: t).isEmpty)

        // Slow drift: 0.04 / 0.5s = 0.08 < 0.5, stays inactive.
        t += 0.5
        #expect(recognizer.process(touches: touches(count: 3, x: 0.54), timestamp: t).isEmpty)
        #expect(!recognizer.isActive)

        // Fast continuation crosses the threshold with enough average speed:
        // dx = 0.10 over 0.6s -> 0.167 < 0.5, still blocked. Restart with a fast swipe instead.
        t += 0.1
        #expect(recognizer.process(touches: touches(count: 3, x: 0.60), timestamp: t).isEmpty)
        #expect(!recognizer.isActive)
        t += 0.02
        #expect(recognizer.process(touches: touches(count: 0), timestamp: t).isEmpty)

        t += 0.1
        #expect(recognizer.process(touches: touches(count: 3, x: 0.50), timestamp: t).isEmpty)
        t += 0.08
        // dx = 0.06 over 0.08s -> 0.75 >= 0.5 -> begins.
        #expect(recognizer.process(touches: touches(count: 3, x: 0.56), timestamp: t) == [
            .began(bindingID: binding.id, fingerCount: 3),
        ])
    }
}
