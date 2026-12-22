import AltSwitchCore
import Foundation

// Headless diagnostic tool for validating raw trackpad input and the swipe recognizer.
// Usage: altswitch-probe [--seconds N] [--verbose]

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
            print("用法: altswitch-probe [--seconds N] [--verbose]")
            print("  --seconds N  监听 N 秒后退出；0 表示一直运行（默认 20）")
            print("  --verbose    每一帧原始触摸都打印")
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

print("== AltSwitch 手势探针 ==")
print("MultitouchSupport 可用: \(MultitouchMonitor.isAvailable ? "是" : "否")")
if !MultitouchMonitor.isAvailable {
    print("错误: \(MultitouchMonitor.lastError)")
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
        print("[dev \(incoming.deviceIndex)] 开始接收触摸帧")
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
            line += "  ==> MATCH \(match.fingerCount) 指 \(match.direction.displayName) -> \(match.action.displayName) (位移 \(String(format: "%.3f", match.displacement)))"
        }
        print(line)
    }
    _ = match
}

let startDate = Date()
do {
    let devices = try monitor.start()
    print("已启动触控板设备数: \(devices)")
} catch {
    print("启动失败: \(error.localizedDescription)")
    exit(1)
}

print("")
print("请用 3 指在触控板上完成以下动作（手指必须接触表面）：")
print("  · 三指下滑 -> 预期: 最小化当前窗口")
print("  · 三指上滑 -> 预期: 打开调度中心")
if options.duration > 0 {
    print("探针将在 \(Int(options.duration)) 秒后自动退出（也可以按 Ctrl+C 结束）。")
    DispatchQueue.main.asyncAfter(deadline: .now() + options.duration) {
        monitor.stop()
        let frameSummary = totalFrames.keys.sorted().map { "dev \($0): \(totalFrames[$0] ?? 0) 帧" }.joined(separator: "，")
        print("\n== 结束 == 收到 \(frameSummary.isEmpty ? "0 帧" : frameSummary)")
        if totalFrames.values.reduce(0, +) == 0 {
            print("没有收到任何触摸帧。请确认使用的是内置/外接触控板，并尝试在系统设置中授予输入监控或辅助功能权限。")
        }
        exit(0)
    }
} else {
    print("探针持续运行中，按 Ctrl+C 退出。")
}

RunLoop.main.run()
_ = startDate
_ = frame
