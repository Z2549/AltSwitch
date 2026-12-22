import AppKit
import SwiftUI
import AltSwitchCore

private enum ResetPrompt: String, Identifiable {
    case all
    case gestures

    var id: String { rawValue }
}

private final class SettingsUIState: ObservableObject {
    @Published var resetPrompt: ResetPrompt?
}

struct SettingsView: View {
    @ObservedObject var configStore: ConfigStore
    @ObservedObject var gestureService: GestureService
    @ObservedObject var status: AppStatus

    @StateObject private var uiState = SettingsUIState()
    @StateObject private var hotkeyRecorder = HotkeyRecorder()

    var body: some View {
        VStack(spacing: 0) {
            header
            tabPicker
            if let warning = configStore.loadWarning {
                warningBanner(warning)
            }
            Divider()
            ScrollView {
                Group {
                    switch status.selectedTab {
                    case .general:
                        generalTab
                    case .appearance:
                        appearanceTab
                    case .gestures:
                        gesturesTab
                    case .permissions:
                        permissionsTab
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(minWidth: 680, minHeight: 560)
        .onAppear {
            configureHotkeyRecorder()
        }
        .onChange(of: status.isRecordingHotkey) { _, isRecording in
            if !isRecording {
                hotkeyRecorder.stop()
            }
        }
        .alert(item: $uiState.resetPrompt) { prompt in
            switch prompt {
            case .all:
                return Alert(
                    title: Text("恢复默认设置？"),
                    message: Text("快捷键、全部手势、切换行为和外观都会恢复为初始值，此操作无法撤销。"),
                    primaryButton: .destructive(Text("恢复默认")) {
                        status.isRecordingHotkey = false
                        configStore.resetToDefaults()
                    },
                    secondaryButton: .cancel(Text("取消"))
                )
            case .gestures:
                return Alert(
                    title: Text("恢复默认手势？"),
                    message: Text("将恢复为“三指下滑最小化当前窗口”“三指上滑打开调度中心”和“三指左右滑动跟手切换窗口”，自定义手势会被移除。"),
                    primaryButton: .destructive(Text("恢复默认手势")) {
                        configStore.config.gestures = GestureBinding.defaults
                    },
                    secondaryButton: .cancel(Text("取消"))
                )
            }
        }
    }

    // MARK: - Header and tabs

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "rectangle.stack.fill")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Color.accentColor)
                .frame(width: 38, height: 38)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.accentColor.opacity(0.12)))
            VStack(alignment: .leading, spacing: 2) {
                Text("AltSwitch")
                    .font(.system(size: 18, weight: .bold))
                Text("窗口切换器与可自定义的触控板手势")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }

    private var tabPicker: some View {
        Picker("", selection: $status.selectedTab) {
            ForEach(SettingsTab.allCases) { tab in
                Text(tab.title).tag(tab)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
    }

    private func warningBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(message)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(10)
        .background(Color.orange.opacity(0.10))
        .padding(.horizontal, 20)
        .padding(.bottom, 10)
    }

    private func configureHotkeyRecorder() {
        hotkeyRecorder.onCapture = { config in
            configStore.config.hotkey = config
            status.hotkeyRecordingMessage = nil
            status.isRecordingHotkey = false
            hotkeyRecorder.stop()
        }
        hotkeyRecorder.onCancel = {
            status.hotkeyRecordingMessage = nil
            status.isRecordingHotkey = false
            hotkeyRecorder.stop()
        }
        hotkeyRecorder.onInvalid = {
            status.hotkeyRecordingMessage = "请同时按下 ⌘、⌥ 或 ⌃ 中的至少一个修饰键（仅 Shift 不够）。"
        }
    }

    private func beginHotkeyRecording() {
        status.hotkeyRecordingMessage = nil
        status.isRecordingHotkey = true
        hotkeyRecorder.start()
    }

    private func cancelHotkeyRecording() {
        status.hotkeyRecordingMessage = nil
        status.isRecordingHotkey = false
        hotkeyRecorder.stop()
    }

    // MARK: - General

    private var generalTab: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsCard(title: "窗口切换快捷键") {
                HStack(spacing: 12) {
                    Text("全局快捷键")
                    Text(configStore.config.hotkey.displayString)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.accentColor.opacity(0.14)))
                    Spacer()
                    if status.isRecordingHotkey {
                        Button("取消录制") {
                            cancelHotkeyRecording()
                        }
                    } else {
                        Button("录制快捷键") {
                            beginHotkeyRecording()
                        }
                    }
                    Button("恢复默认") {
                        cancelHotkeyRecording()
                        configStore.config.hotkey = HotkeyConfig()
                    }
                    .disabled(configStore.config.hotkey == HotkeyConfig() && !status.isRecordingHotkey)
                }
                if status.isRecordingHotkey {
                    Label("请按下新的组合键（至少包含 ⌘、⌥、⌃ 之一），按 Esc 取消。", systemImage: "keyboard.badge.ellipsis")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let message = status.hotkeyRecordingMessage {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                hotkeyStatusLine
            }

            SettingsCard(title: "切换行为") {
                Toggle("包含最小化窗口", isOn: $configStore.config.switcher.includeMinimizedWindows)
                    .toggleStyle(.switch)
                Toggle("列表循环选择（到达末尾后回到开头）", isOn: $configStore.config.switcher.wrapSelection)
                    .toggleStyle(.switch)
                Toggle("松开修饰键时确认切换", isOn: $configStore.config.switcher.confirmOnModifierRelease)
                    .toggleStyle(.switch)
                Text("关闭后，按快捷键打开的切换器不会随修饰键松开而关闭；按 ↵、点击窗口或按 Esc 结束。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            SettingsCard(title: "配置文件") {
                HStack(spacing: 10) {
                    Text(configStore.configFileURL.path)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                    Spacer()
                    Button("在 Finder 中显示") {
                        NSWorkspace.shared.activateFileViewerSelecting([configStore.configFileURL])
                    }
                    Button("恢复默认设置…") {
                        uiState.resetPrompt = .all
                    }
                }
                Text("配置保存为 JSON，可直接编辑；修改后重启 AltSwitch 或在“权限与关于”中重新加载。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var hotkeyStatusLine: some View {
        if status.isRecordingHotkey {
            Label("录制中，全局快捷键已暂时停用。", systemImage: "pause.circle.fill")
                .font(.caption)
                .foregroundStyle(.orange)
        } else if status.hotkeyRegistered {
            Label("快捷键已生效。", systemImage: "checkmark.circle.fill")
                .font(.caption)
                .foregroundStyle(.green)
        } else {
            Label(status.hotkeyError ?? "快捷键尚未生效。", systemImage: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundStyle(.orange)
        }
    }

    // MARK: - Appearance

    private var appearanceTab: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsCard(title: "布局与主题") {
                settingRow("外观主题") {
                    Picker("", selection: $configStore.config.appearance.theme) {
                        ForEach(ThemeOption.allCases) { Text($0.displayName).tag($0) }
                    }
                    .labelsHidden()
                    .frame(width: 240)
                }
                settingRow("布局") {
                    Picker("", selection: $configStore.config.appearance.layout) {
                        ForEach(SwitcherLayout.allCases) { Text($0.displayName).tag($0) }
                    }
                    .labelsHidden()
                    .frame(width: 240)
                }
                settingRow("显示内容") {
                    Picker("", selection: $configStore.config.appearance.contentMode) {
                        ForEach(SwitcherContentMode.allCases) { Text($0.displayName).tag($0) }
                    }
                    .labelsHidden()
                    .frame(width: 240)
                }
                settingRow("显示位置") {
                    Picker("", selection: $configStore.config.appearance.panelPosition) {
                        ForEach(PanelPosition.allCases) { Text($0.displayName).tag($0) }
                    }
                    .labelsHidden()
                    .frame(width: 240)
                }

                Divider()

                if configStore.config.appearance.layout == .grid {
                    settingRow("每行列数") {
                        Stepper(value: $configStore.config.appearance.columns, in: 2...8) {
                            Text("\(configStore.config.appearance.columns) 列")
                                .monospacedDigit()
                                .frame(width: 54, alignment: .trailing)
                        }
                        .frame(width: 240, alignment: .trailing)
                    }
                    settingRow("最多显示行数") {
                        Stepper(value: $configStore.config.appearance.maxRows, in: 1...5) {
                            Text("\(configStore.config.appearance.maxRows) 行")
                                .monospacedDigit()
                                .frame(width: 54, alignment: .trailing)
                        }
                        .frame(width: 240, alignment: .trailing)
                    }
                } else {
                    settingRow("列表宽度") {
                        sliderWithValue(
                            value: $configStore.config.appearance.listWidth,
                            range: 320...720,
                            step: 10,
                            text: "\(Int(configStore.config.appearance.listWidth)) pt"
                        )
                    }
                }
                if configStore.config.appearance.contentMode == .windowThumbnail {
                    settingRow("缩略图宽度") {
                        sliderWithValue(
                            value: $configStore.config.appearance.thumbnailWidth,
                            range: 100...280,
                            step: 2,
                            text: "\(Int(configStore.config.appearance.thumbnailWidth)) pt"
                        )
                    }
                } else {
                    settingRow("窗口图标大小") {
                        sliderWithValue(
                            value: $configStore.config.appearance.iconSize,
                            range: 40...128,
                            step: 2,
                            text: "\(Int(configStore.config.appearance.iconSize)) pt"
                        )
                    }
                }
            }

            if configStore.config.appearance.contentMode == .windowThumbnail {
                SettingsCard(title: "实时窗口缩略图权限") {
                    HStack(spacing: 10) {
                        Image(systemName: status.screenRecordingGranted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(status.screenRecordingGranted ? Color.green : Color.orange)
                            .font(.system(size: 15))
                        Text(status.screenRecordingGranted
                             ? "屏幕录制权限已授权，切换器打开期间会持续刷新窗口画面。"
                             : "需要“屏幕录制”权限才能显示窗口画面；未授权或窗口无法捕获时会回退为应用图标。")
                            .font(.system(size: 12.5))
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        if !status.screenRecordingGranted {
                            Button("请求授权") {
                                PermissionsManager.requestScreenRecordingIfNeeded()
                                status.screenRecordingGranted = PermissionsManager.isScreenRecordingGranted
                            }
                            Button("打开系统设置") {
                                PermissionsManager.openScreenRecordingSettings()
                            }
                        }
                    }
                    Text("授权后如未立即生效，请退出并重新启动 AltSwitch。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            SettingsCard(title: "文字与提示") {
                Toggle("显示窗口标题", isOn: $configStore.config.appearance.showTitles)
                    .toggleStyle(.switch)
                Toggle("同时显示应用名称", isOn: $configStore.config.appearance.showAppNames)
                    .toggleStyle(.switch)
                    .disabled(!configStore.config.appearance.showTitles)
                Toggle("在底部显示操作提示", isOn: $configStore.config.appearance.showHints)
                    .toggleStyle(.switch)
            }

            SettingsCard(title: "面板样式") {
                settingRow("背景不透明度") {
                    sliderWithValue(
                        value: $configStore.config.appearance.backgroundOpacity,
                        range: 0.35...1.0,
                        step: 0.01,
                        text: "\(Int((configStore.config.appearance.backgroundOpacity * 100).rounded()))%"
                    )
                }
                settingRow("圆角") {
                    sliderWithValue(
                        value: $configStore.config.appearance.cornerRadius,
                        range: 8...32,
                        step: 1,
                        text: "\(Int(configStore.config.appearance.cornerRadius)) pt"
                    )
                }
                settingRow("打开动画时长") {
                    sliderWithValue(
                        value: $configStore.config.appearance.animationSpeed,
                        range: 0...0.5,
                        step: 0.01,
                        text: String(format: "%.2f 秒", configStore.config.appearance.animationSpeed)
                    )
                }
                Text("外观修改会在下次打开切换器时生效；实时窗口缩略图会在切换器打开期间持续刷新窗口内容。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func settingRow<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(title)
                .font(.system(size: 13))
            Spacer(minLength: 12)
            content()
        }
    }

    private func sliderWithValue(value: Binding<Double>, range: ClosedRange<Double>, step: Double, text: String) -> some View {
        HStack(spacing: 8) {
            Slider(value: value, in: range, step: step)
                .frame(width: 158)
            Text(text)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 66, alignment: .trailing)
        }
        .frame(width: 240, alignment: .trailing)
    }

    // MARK: - Gestures

    private var conflictNotes: [String] {
        SystemGestureDetector.conflictNotes(for: configStore.config.gestures)
    }

    private var gesturesTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            gestureEngineCard
            if !conflictNotes.isEmpty {
                conflictCard
            }
            HStack(spacing: 10) {
                Text("手势列表")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text("\(configStore.config.gestures.count) 项")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("恢复默认手势") {
                    uiState.resetPrompt = .gestures
                }
                Button("添加手势") {
                    addGesture()
                }
            }
            if configStore.config.gestures.isEmpty {
                Text("还没有手势。点击“添加手势”创建一个，例如：三指上滑 → 打开调度中心。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 8)
            } else {
                ForEach($configStore.config.gestures) { $binding in
                    GestureBindingEditor(
                        binding: $binding,
                        isConflicting: configStore.config.conflictingGestureBindingIDs.contains(binding.id),
                        onDelete: { removeGesture(id: binding.id) }
                    )
                }
            }
            Text("手势只在手指实际接触触控板时识别；位移和速度同时达到阈值才会触发。左右“跟手切换”在抬手时打开高亮窗口；同一手指数下它会占用左右方向并优先于左右触发动作，重复手势仅第一条生效。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var gestureEngineCard: some View {
        SettingsCard(title: "手势引擎") {
            HStack(alignment: .center, spacing: 10) {
                Circle()
                    .fill(gestureService.isRunning ? Color.green : Color.orange)
                    .frame(width: 9, height: 9)
                VStack(alignment: .leading, spacing: 3) {
                    if gestureService.isRunning {
                        Text("运行中 · 已连接 \(gestureService.deviceCount) 个触控板设备")
                            .font(.system(size: 13, weight: .medium))
                    } else {
                        Text(gestureService.lastError.map { "未运行：\($0)" } ?? "未运行")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.orange)
                    }
                    Text("当前接触手指：\(gestureService.activeFingerCount) · 最近识别：\(gestureService.lastMatchDescription)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer()
                Button("重启引擎") {
                    gestureService.stop()
                    gestureService.start()
                }
            }
            if let error = gestureService.lastError {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            Text("在触控板上实际接触并滑动，可在这里看到手指数量与最近识别结果。默认使用三指：下滑最小化、上滑调度中心、左右滑动跟手切换窗口。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var conflictCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 6) {
                Text("可能被系统手势抢占")
                    .font(.system(size: 13, weight: .semibold))
                ForEach(conflictNotes, id: \.self) { note in
                    Text("· \(note)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text("本程序只能监听原始触摸，无法阻止系统响应已开启的手势。请到“系统设置 > 触控板 > 更多手势”关闭冲突的“调度中心 / App Exposé”手势，或改用其他手指数。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("打开触控板设置") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.trackpad") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.orange.opacity(0.10)))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.orange.opacity(0.35), lineWidth: 1)
        )
    }

    private func addGesture() {
        var reserved = Set<String>()
        for binding in configStore.config.gestures {
            if binding.mode == .swipeSwitcher {
                reserved.insert("\(binding.fingerCount)-horizontal")
                reserved.insert("\(binding.fingerCount)-left")
                reserved.insert("\(binding.fingerCount)-right")
            } else {
                reserved.insert("\(binding.fingerCount)-\(binding.direction.rawValue)")
            }
        }
        for fingers in 3...5 {
            for direction in SwipeDirection.allCases where !reserved.contains("\(fingers)-\(direction.rawValue)") {
                let binding = GestureBinding(
                    fingerCount: fingers,
                    direction: direction,
                    action: .nextWindow
                )
                configStore.config.gestures.append(binding)
                return
            }
        }
        configStore.config.gestures.append(
            GestureBinding(fingerCount: 5, direction: .up, action: .openSwitcher)
        )
    }

    private func removeGesture(id: UUID) {
        configStore.config.gestures.removeAll { $0.id == id }
    }

    // MARK: - Permissions and about

    private var permissionsTab: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsCard(title: "辅助功能权限") {
                HStack(spacing: 10) {
                    Image(systemName: status.accessibilityTrusted ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                        .foregroundStyle(status.accessibilityTrusted ? Color.green : Color.orange)
                        .font(.system(size: 16))
                    Text(status.accessibilityTrusted ? "已授权" : "未授权")
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Button("重新检测") {
                        status.accessibilityTrusted = PermissionsManager.isAccessibilityTrusted
                    }
                    Button("请求授权") {
                        PermissionsManager.promptAccessibilityIfNeeded()
                        status.accessibilityTrusted = PermissionsManager.isAccessibilityTrusted
                    }
                    Button("打开系统设置") {
                        PermissionsManager.openAccessibilitySettings()
                    }
                }
                Text("用于读取窗口列表、切换到指定窗口、最小化当前窗口以及发送系统快捷键。首次授权后如果状态没有更新，请退出并重新打开 AltSwitch。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            SettingsCard(title: "屏幕录制权限") {
                HStack(spacing: 10) {
                    Image(systemName: status.screenRecordingGranted ? "record.circle.fill" : "record.circle")
                        .foregroundStyle(status.screenRecordingGranted ? Color.green : Color.orange)
                        .font(.system(size: 16))
                    Text(status.screenRecordingGranted ? "已授权" : "未授权")
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Button("重新检测") {
                        status.screenRecordingGranted = PermissionsManager.isScreenRecordingGranted
                    }
                    Button("请求授权") {
                        PermissionsManager.requestScreenRecordingIfNeeded()
                        status.screenRecordingGranted = PermissionsManager.isScreenRecordingGranted
                    }
                    Button("打开系统设置") {
                        PermissionsManager.openScreenRecordingSettings()
                    }
                }
                Text("仅“实时窗口缩略图”显示模式需要此权限；应用图标模式、窗口切换和手势功能都不需要屏幕录制。授权后如未生效，请退出并重新启动 AltSwitch。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            SettingsCard(title: "触控板手势引擎") {
                HStack(spacing: 10) {
                    Image(systemName: gestureService.isRunning ? "hand.draw.fill" : "hand.raised.slash")
                        .foregroundStyle(gestureService.isRunning ? Color.green : Color.orange)
                        .font(.system(size: 15))
                    Text(gestureService.isRunning ? "私有触摸监听运行中（\(gestureService.deviceCount) 个设备）" : (gestureService.lastError ?? "未运行"))
                        .font(.system(size: 13, weight: .medium))
                    Spacer()
                    Button("重启引擎") {
                        gestureService.stop()
                        gestureService.start()
                    }
                }
                Text("手势识别不依赖屏幕录制权限。如果重启后仍收不到触摸帧，可在“系统设置 > 隐私与安全性 > 输入监控”中检查 AltSwitch 是否被允许。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            SettingsCard(title: "关于 AltSwitch") {
                HStack(spacing: 10) {
                    Text("版本")
                        .foregroundStyle(.secondary)
                    Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0")
                        .font(.system(size: 12, design: .monospaced))
                    Spacer()
                    Button("在 Finder 中显示配置文件") {
                        NSWorkspace.shared.activateFileViewerSelecting([configStore.configFileURL])
                    }
                    Button("重新加载配置") {
                        configStore.reloadFromDisk()
                    }
                }
                Text("窗口切换器（应用图标 / 实时窗口缩略图）+ 可自定义的触控板手势。跨 Space 专项优化、多套配置、登录时启动等会在后续阶段补充。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - Shared components

private struct SettingsCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
        )
    }
}

private struct GestureBindingEditor: View {
    @Binding var binding: GestureBinding
    let isConflicting: Bool
    let onDelete: () -> Void

    private let parameterColumns = [
        GridItem(.flexible(minimum: 180), spacing: 16, alignment: .leading),
        GridItem(.flexible(minimum: 180), spacing: 16, alignment: .leading),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Toggle("", isOn: $binding.isEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                Image(systemName: binding.mode == .swipeSwitcher ? "hand.draw" : binding.direction.symbolName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(binding.isEnabled ? Color.accentColor : Color.secondary)
                    .frame(width: 16)
                Text(binding.gestureDisplayName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(binding.isEnabled ? Color.primary : Color.secondary)
                if isConflicting {
                    Label("手势冲突，仅部分生效", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                Spacer()
                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
                .help("删除手势")
            }

            Picker("手势类型", selection: $binding.mode) {
                ForEach(GestureMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            .frame(maxWidth: 300, alignment: .leading)

            if binding.mode == .swipeSwitcher {
                swipeSwitcherSettings
            } else {
                actionSettings
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(nsColor: .windowBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(
                    isConflicting ? Color.orange.opacity(0.8) : Color.primary.opacity(0.08),
                    lineWidth: 1
                )
        )
        .opacity(binding.isEnabled ? 1.0 : 0.68)
    }

    @ViewBuilder
    private var actionSettings: some View {
        HStack(spacing: 12) {
            Picker("手指数", selection: $binding.fingerCount) {
                ForEach(Array(3...5), id: \.self) { count in
                    Text("\(count) 指").tag(count)
                }
            }
            .frame(width: 160)

            Picker("方向", selection: $binding.direction) {
                ForEach(SwipeDirection.allCases) { direction in
                    Label(direction.displayName, systemImage: direction.symbolName).tag(direction)
                }
            }
            .frame(width: 180)

            Spacer(minLength: 0)
        }

        Picker("执行动作", selection: $binding.action) {
            ForEach(GestureAction.allCases) { action in
                Label(action.displayName, systemImage: action.symbolName).tag(action)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)

        LazyVGrid(columns: parameterColumns, alignment: .leading, spacing: 10) {
            parameterSlider(
                title: "触发距离 \(Int((binding.distanceThreshold * 100).rounded()))%",
                help: "累计位移达到触控板高度的该比例时触发",
                value: $binding.distanceThreshold,
                range: 0.04...0.40,
                step: 0.01
            )
            parameterSlider(
                title: "最低速度 \(String(format: "%.2f", binding.minimumVelocity))",
                help: "归一化位移/秒；设为 0 可关闭速度限制",
                value: $binding.minimumVelocity,
                range: 0...2.0,
                step: 0.05
            )
            parameterSlider(
                title: "冷却 \(String(format: "%.1f", binding.cooldown)) 秒",
                help: "触发后需抬手并等待该时长才能再次触发",
                value: $binding.cooldown,
                range: 0.1...2.0,
                step: 0.1
            )
        }
    }

    @ViewBuilder
    private var swipeSwitcherSettings: some View {
        HStack(spacing: 12) {
            Picker("手指数", selection: $binding.fingerCount) {
                ForEach(Array(3...5), id: \.self) { count in
                    Text("\(count) 指").tag(count)
                }
            }
            .frame(width: 160)
            Spacer(minLength: 0)
        }

        Text("左右滑动打开切换器，高亮项随手指左右移动；所有手指抬起时打开当前高亮的窗口，按 Esc 取消。")
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

        LazyVGrid(columns: parameterColumns, alignment: .leading, spacing: 10) {
            parameterSlider(
                title: "激活距离 \(Int((binding.distanceThreshold * 100).rounded()))%",
                help: "横向滑动超过触控板宽度的该比例后打开切换器",
                value: $binding.distanceThreshold,
                range: 0.015...0.15,
                step: 0.005
            )
            parameterSlider(
                title: "每格距离 \(Int((binding.stepDistance * 100).rounded()))%",
                help: "激活后手指再横向移动该比例的距离，选择移动一格",
                value: $binding.stepDistance,
                range: 0.015...0.15,
                step: 0.005
            )
            parameterSlider(
                title: "最低速度 \(String(format: "%.2f", binding.minimumVelocity))（0 为关闭）",
                help: "归一化位移/秒；设为 0 可关闭速度限制",
                value: $binding.minimumVelocity,
                range: 0...2.0,
                step: 0.05
            )
            parameterSlider(
                title: "冷却 \(String(format: "%.1f", binding.cooldown)) 秒",
                help: "松手打开窗口后，等待该时长才能再次触发",
                value: $binding.cooldown,
                range: 0.1...2.0,
                step: 0.1
            )
        }
    }

    private func parameterSlider(
        title: String,
        help: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Slider(value: value, in: range, step: step)
                .frame(maxWidth: .infinity)
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .help(help)
    }
}
