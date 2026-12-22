import AltSwitchCore
import Foundation

// Headless diagnostic tool for validating raw trackpad input and the swipe recognizer.
// Usage: altswitch-probe [--seconds N] [--verbose]

L10n.language = .english

struct ProbeOptions {
    var duration: Double = 20
    var verbose = false
}

func parseOptions() -> ProbeOptions {
    var options = ProbeOptions()
    let args = Array(CommandLine.arguments.dropFirst())
    var index = 0
    while index < args.count {
        switch args[index] {
        case "--seconds":
            if index + 1 < args.count, let value = Double(args[index + 1]) {
                options.duration = max(value, 0)
                index += 1
            }
        case "--verbose", "-v":
            options.verbose = true
        case "--help", "-h":
            print("Usage: altswitch-probe [--seconds N] [--verbose]")
            print("  --seconds N  Stop after N seconds; 0 runs until interrupted (default 20)")
            print("  --verbose    Print every raw touch frame")
            exit(0)
        default:
            break
        }
        index += 1
    }
    return options
}

func format(_ value: Double) -> String {
    String(format: "%+.3f", value)
}

let options = parseOptions()

print("== AltSwitch Gesture Probe ==")
print("MultitouchSupport available: \(MultitouchMonitor.isAvailable ? "yes" : "no")")
if !MultitouchMonitor.isAvailable {
    print("Error: \(MultitouchMonitor.lastError)")
    exit(1)
}

let monitor = MultitouchMonitor(delivery: .mainQueue)
var recognizers: [Int: GestureRecognizer] = [:]
var lastReportedFingerCount: [Int: Int] = [:]
var lastIdlePrintTime: [Int: Double] = [:]
var totalFrames: [Int: Int] = [:]
var frame: TouchFrame?

monitor.onFrame = { incoming in
    frame = incoming
    let recognizer: GestureRecognizer
    if let existing = recognizers[incoming.deviceIndex] {
        recognizer = existing
    } else {
        let created = GestureRecognizer(bindings: GestureBinding.defaults)
        recognizers[incoming.deviceIndex] = created
        recognizer = created
        print("[dev \(incoming.deviceIndex)] receiving touch frames")
    }

    let match = recognizer.process(touches: incoming.touches, timestamp: incoming.timestamp)
    let activeTouches = incoming.touches.filter(\.isTouching)
    totalFrames[incoming.deviceIndex, default: 0] += 1

    let countChanged = lastReportedFingerCount[incoming.deviceIndex] != activeTouches.count
    lastReportedFingerCount[incoming.deviceIndex] = activeTouches.count

    let shouldPrint: Bool
    if options.verbose {
        shouldPrint = true
    } else if !activeTouches.isEmpty || countChanged {
        shouldPrint = true
    } else if let last = lastIdlePrintTime[incoming.deviceIndex] {
        shouldPrint = incoming.timestamp - last >= 0.5
    } else {
        shouldPrint = true
    }

    if shouldPrint {
        if activeTouches.isEmpty {
            lastIdlePrintTime[incoming.deviceIndex] = incoming.timestamp
        }
        let states = incoming.touches.map { String($0.state) }.joined(separator: ",")
        var line = String(
            format: "t=%7.3f raw=%5d dev=%d active=%d states=[%@] delta=(%@,%@)",
            incoming.timestamp,
            incoming.rawFrame,
            incoming.deviceIndex,
            activeTouches.count,
            states,
            format(recognizer.deltaX),
            format(recognizer.deltaY)
        )
        if !activeTouches.isEmpty {
            let centroidX = activeTouches.map(\.x).reduce(0, +) / Double(activeTouches.count)
            let centroidY = activeTouches.map(\.y).reduce(0, +) / Double(activeTouches.count)
            line += String(format: " centroid=(%.3f,%.3f)", centroidX, centroidY)
        }
        if let match {
            line += "  ==> MATCH \(match.fingerCount)-finger \(match.direction.displayName) -> \(match.action.displayName) (travel \(String(format: "%.3f", match.displacement)))"
        }
        print(line)
    }
    _ = match
}

let startDate = Date()
do {
    let devices = try monitor.start()
    print("Started trackpad devices: \(devices)")
} catch {
    print("Failed to start: \(error.localizedDescription)")
    exit(1)
}

print("")
print("Use three fingers on the trackpad to perform the following (fingers must touch the surface):")
print("  · Swipe down -> expected: Minimize Current Window")
print("  · Swipe up   -> expected: Open Mission Control")
if options.duration > 0 {
    print("The probe exits automatically after \(Int(options.duration)) seconds (or press Ctrl+C to quit).")
    DispatchQueue.main.asyncAfter(deadline: .now() + options.duration) {
        monitor.stop()
        let frameSummary = totalFrames.keys.sorted().map { "dev \($0): \(totalFrames[$0] ?? 0) frames" }.joined(separator: ", ")
        print("\n== Done == received \(frameSummary.isEmpty ? "0 frames" : frameSummary)")
        if totalFrames.values.reduce(0, +) == 0 {
            print("No touch frames received. Make sure you are using a built-in or external trackpad, and try granting Input Monitoring or Accessibility permission in System Settings.")
        }
        exit(0)
    }
} else {
    print("Probe running continuously; press Ctrl+C to quit.")
}

RunLoop.main.run()
_ = startDate
_ = frame
