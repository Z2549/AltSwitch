import Testing
@testable import AltSwitchCore

@Suite("GestureRecognizer")
struct GestureRecognizerTests {
    private func touches(count: Int, state: Int = 4, x: Double = 0.5, y: Double = 0.5) -> [TouchPoint] {
        (0..<count).map { index in
            TouchPoint(
                identifier: index + 1,
                state: state,
                x: x + Double(index) * 0.02,
                y: y
            )
        }
    }

    @Test func threeFingerDownTriggersMinimize() {
        let recognizer = GestureRecognizer()
        var t = 10.0
        #expect(recognizer.process(touches: touches(count: 3, y: 0.60), timestamp: t) == nil)
        for step in 1...5 {
            t += 0.02
            #expect(recognizer.process(touches: touches(count: 3, y: 0.60 - Double(step) * 0.02), timestamp: t) == nil)
        }
        t += 0.02
        let match = recognizer.process(touches: touches(count: 3, y: 0.60 - 0.15), timestamp: t)
        #expect(match?.action == .minimizeWindow)
        #expect(match?.fingerCount == 3)
        #expect(match?.direction == .down)
    }

    @Test func threeFingerUpTriggersMissionControl() {
        let recognizer = GestureRecognizer()
        var t = 20.0
        #expect(recognizer.process(touches: touches(count: 3, y: 0.30), timestamp: t) == nil)
        t += 0.05
        #expect(recognizer.process(touches: touches(count: 3, y: 0.36), timestamp: t) == nil)
        t += 0.10
        let match = recognizer.process(touches: touches(count: 3, y: 0.45), timestamp: t)
        #expect(match?.action == .missionControl)
        #expect(match?.direction == .up)
        #expect(match?.fingerCount == 3)
    }

    @Test func hoveringTouchesAreIgnored() {
        let recognizer = GestureRecognizer()
        var t = 0.0
        #expect(recognizer.process(touches: touches(count: 3, state: 2, y: 0.5), timestamp: t) == nil)
        #expect(recognizer.activeFingerCount == 0)
        for step in 1...10 {
            t += 0.02
            #expect(recognizer.process(touches: touches(count: 3, state: 6, y: 0.5 - Double(step) * 0.03), timestamp: t) == nil)
        }
        #expect(recognizer.activeFingerCount == 0)
    }

    @Test func wrongFingerCountDoesNotTrigger() {
        let recognizer = GestureRecognizer()
        var t = 0.0
        #expect(recognizer.process(touches: touches(count: 2, y: 0.6), timestamp: t) == nil)
        for step in 1...10 {
            t += 0.02
            #expect(recognizer.process(touches: touches(count: 2, y: 0.6 - Double(step) * 0.04), timestamp: t) == nil)
        }
        #expect(recognizer.process(touches: touches(count: 4, y: 0.2), timestamp: t + 0.02) == nil)
    }

    @Test func slowSwipeBelowVelocityThresholdDoesNotTrigger() {
        let recognizer = GestureRecognizer()
        var t = 0.0
        #expect(recognizer.process(touches: touches(count: 3, y: 0.6), timestamp: t) == nil)
        for step in 1...8 {
            t += 0.20 // 1.6 seconds total; velocity = 0.16 / 1.6 = 0.10 < 0.25
            #expect(recognizer.process(touches: touches(count: 3, y: 0.6 - Double(step) * 0.02), timestamp: t) == nil)
        }
    }

    @Test func diagonalSwipeDoesNotTrigger() {
        let recognizer = GestureRecognizer()
        var t = 0.0
        #expect(recognizer.process(touches: touches(count: 3, x: 0.5, y: 0.6), timestamp: t) == nil)
        t += 0.05
        // Move equally in x and y; axis dominance ratio is not met.
        let diagonal = (0..<3).map { index in
            TouchPoint(identifier: index + 1, state: 4, x: 0.5 + Double(index) * 0.02 + 0.15, y: 0.6 - 0.15)
        }
        #expect(recognizer.process(touches: diagonal, timestamp: t) == nil)
    }

    @Test func onlyFiresOncePerSwipeAndRearmsAfterLiftAndCooldown() {
        let recognizer = GestureRecognizer()
        var t = 0.0
        #expect(recognizer.process(touches: touches(count: 3, y: 0.6), timestamp: t) == nil)
        t += 0.1
        let first = recognizer.process(touches: touches(count: 3, y: 0.4), timestamp: t)
        #expect(first?.action == .minimizeWindow)
        // Further movement without lifting must not fire again.
        t += 0.05
        #expect(recognizer.process(touches: touches(count: 3, y: 0.2), timestamp: t) == nil)
        // Lifting before cooldown elapsed must not rearm.
        t += 0.05
        #expect(recognizer.process(touches: touches(count: 0), timestamp: t) == nil)
        t += 0.1
        #expect(recognizer.process(touches: touches(count: 3, y: 0.6), timestamp: t) == nil)
        // Stay in fired state while the new touch moves.
        t += 0.02
        #expect(recognizer.process(touches: touches(count: 3, y: 0.4), timestamp: t) == nil)
        // Lift after cooldown, then a fresh swipe fires again.
        t += 0.02
        #expect(recognizer.process(touches: touches(count: 0), timestamp: t) == nil)
        t += 0.70
        #expect(recognizer.process(touches: touches(count: 0), timestamp: t) == nil)
        #expect(recognizer.process(touches: touches(count: 3, y: 0.6), timestamp: t + 0.01) == nil)
        t += 0.10
        let second = recognizer.process(touches: touches(count: 3, y: 0.4), timestamp: t)
        #expect(second?.action == .minimizeWindow)
    }

    @Test func fingerCountChangeMidSwipeRestartsRecognition() {
        let recognizer = GestureRecognizer(bindings: [
            GestureBinding(fingerCount: 3, direction: .down, action: .minimizeWindow),
            GestureBinding(fingerCount: 4, direction: .down, action: .appExpose),
        ])
        var t = 0.0
        #expect(recognizer.process(touches: touches(count: 3, y: 0.8), timestamp: t) == nil)
        t += 0.05
        #expect(recognizer.process(touches: touches(count: 4, y: 0.6), timestamp: t) == nil)
        t += 0.08
        let match = recognizer.process(touches: touches(count: 4, y: 0.45), timestamp: t)
        #expect(match?.action == .appExpose)
        #expect(match?.fingerCount == 4)
    }

    @Test func disabledBindingNeverFires() {
        var binding = GestureBinding(fingerCount: 3, direction: .down, action: .minimizeWindow)
        binding.isEnabled = false
        let recognizer = GestureRecognizer(bindings: [binding])
        var t = 0.0
        #expect(recognizer.process(touches: touches(count: 3, y: 0.7), timestamp: t) == nil)
        t += 0.1
        #expect(recognizer.process(touches: touches(count: 3, y: 0.3), timestamp: t) == nil)
        t += 0.1
        #expect(recognizer.process(touches: touches(count: 3, y: 0.1), timestamp: t) == nil)
    }

    @Test func firstBindingWinsOnDuplicateGesture() {
        let first = GestureBinding(fingerCount: 3, direction: .down, action: .minimizeWindow)
        let second = GestureBinding(fingerCount: 3, direction: .down, action: .showDesktop)
        let recognizer = GestureRecognizer(bindings: [first, second])
        var t = 0.0
        #expect(recognizer.process(touches: touches(count: 3, y: 0.7), timestamp: t) == nil)
        t += 0.1
        let match = recognizer.process(touches: touches(count: 3, y: 0.4), timestamp: t)
        #expect(match?.bindingID == first.id)
    }
}
