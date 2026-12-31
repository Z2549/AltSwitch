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
                    title: Text(L10n.t("dialog.resetAll.title")),
                    message: Text(L10n.t("dialog.resetAll.message")),
                    primaryButton: .destructive(Text(L10n.t("common.restoreDefault"))) {
                        status.isRecordingHotkey = false
                        configStore.resetToDefaults()
                    },
                    secondaryButton: .cancel(Text(L10n.t("common.cancel")))
                )
            case .gestures:
                return Alert(
                    title: Text(L10n.t("dialog.resetGestures.title")),
                    message: Text(L10n.t("dialog.resetGestures.message")),
                    primaryButton: .destructive(Text(L10n.t("common.restoreDefaultGestures"))) {
                        configStore.config.gestures = GestureBinding.defaults
                    },
                    secondaryButton: .cancel(Text(L10n.t("common.cancel")))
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
                Text(L10n.t("settings.header.subtitle"))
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
            status.hotkeyRecordingMessage = L10n.t("settings.hotkey.recordingInvalid")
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
            SettingsCard(title: L10n.t("settings.language.title")) {
                settingRow(L10n.t("settings.language.label")) {
                    Picker("", selection: Binding(
                        get: { configStore.config.language },
                        set: { newLanguage in
                            L10n.language = newLanguage
                            configStore.config.language = newLanguage
                        }
                    )) {
                        ForEach(AppLanguage.allCases) { language in
                            Text(language.displayName).tag(language)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 240)
                }
                Text(L10n.t("settings.language.note"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            SettingsCard(title: L10n.t("settings.hotkey.cardTitle")) {
                HStack(spacing: 12) {
                    Text(L10n.t("settings.hotkey.globalShortcut"))
                    Text(configStore.config.hotkey.displayString)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.accentColor.opacity(0.14)))
                    Spacer()
                    if status.isRecordingHotkey {
                        Button(L10n.t("settings.hotkey.cancelRecording")) {
                            cancelHotkeyRecording()
                        }
                    } else {
                        Button(L10n.t("settings.hotkey.record")) {
                            beginHotkeyRecording()
                        }
                    }
                    Button(L10n.t("common.restoreDefault")) {
                        cancelHotkeyRecording()
                        configStore.config.hotkey = HotkeyConfig()
                    }
                    .disabled(configStore.config.hotkey == HotkeyConfig() && !status.isRecordingHotkey)
                }
                if status.isRecordingHotkey {
                    Label(L10n.t("settings.hotkey.recordingPrompt"), systemImage: "keyboard.badge.ellipsis")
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

            SettingsCard(title: L10n.t("settings.behavior.cardTitle")) {
                Toggle(L10n.t("settings.behavior.includeMinimized"), isOn: $configStore.config.switcher.includeMinimizedWindows)
                    .toggleStyle(.switch)
                Toggle(L10n.t("settings.behavior.wrap"), isOn: $configStore.config.switcher.wrapSelection)
                    .toggleStyle(.switch)
                Toggle(L10n.t("settings.behavior.confirmOnRelease"), isOn: $configStore.config.switcher.confirmOnModifierRelease)
                    .toggleStyle(.switch)
                Text(L10n.t("settings.behavior.confirmOnRelease.note"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Divider()
                Toggle(L10n.t("settings.behavior.showMenuBarIcon"), isOn: $configStore.config.showMenuBarIcon)
                    .toggleStyle(.switch)
                Text(L10n.t("settings.behavior.showMenuBarIcon.note"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            SettingsCard(title: L10n.t("settings.config.cardTitle")) {
                HStack(spacing: 10) {
                    Text(configStore.configFileURL.path)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                    Spacer()
                    Button(L10n.t("common.showInFinder")) {
                        NSWorkspace.shared.activateFileViewerSelecting([configStore.configFileURL])
                    }
                    Button(L10n.t("settings.config.restoreAll")) {
                        uiState.resetPrompt = .all
                    }
                }
                Text(L10n.t("settings.config.note"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var hotkeyStatusLine: some View {
        if status.isRecordingHotkey {
            Label(L10n.t("settings.hotkey.recordingPaused"), systemImage: "pause.circle.fill")
                .font(.caption)
                .foregroundStyle(.orange)
        } else if status.hotkeyRegistered {
            Label(L10n.t("settings.hotkey.active"), systemImage: "checkmark.circle.fill")
                .font(.caption)
                .foregroundStyle(.green)
        } else {
            Label(status.hotkeyError ?? L10n.t("settings.hotkey.inactive"), systemImage: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundStyle(.orange)
        }
    }

    // MARK: - Appearance

    private var appearanceTab: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsCard(title: L10n.t("settings.appearance.cardTitle")) {
                settingRow(L10n.t("settings.appearance.theme")) {
                    Picker("", selection: $configStore.config.appearance.theme) {
                        ForEach(ThemeOption.allCases) { Text($0.displayName).tag($0) }
                    }
                    .labelsHidden()
                    .frame(width: 240)
                }
                settingRow(L10n.t("settings.appearance.layout")) {
                    Picker("", selection: $configStore.config.appearance.layout) {
                        ForEach(SwitcherLayout.allCases) { Text($0.displayName).tag($0) }
                    }
                    .labelsHidden()
                    .frame(width: 240)
                }
                settingRow(L10n.t("settings.appearance.content")) {
                    Picker("", selection: $configStore.config.appearance.contentMode) {
                        ForEach(SwitcherContentMode.allCases) { Text($0.displayName).tag($0) }
                    }
                    .labelsHidden()
                    .frame(width: 240)
                }
                settingRow(L10n.t("settings.appearance.position")) {
                    Picker("", selection: $configStore.config.appearance.panelPosition) {
                        ForEach(PanelPosition.allCases) { Text($0.displayName).tag($0) }
                    }
                    .labelsHidden()
                    .frame(width: 240)
                }

                Divider()

                if configStore.config.appearance.layout == .grid {
                    settingRow(L10n.t("settings.appearance.columns")) {
                        Stepper(value: $configStore.config.appearance.columns, in: 2...8) {
                            Text(L10n.t("settings.appearance.columns.value", String(configStore.config.appearance.columns)))
                                .monospacedDigit()
                                .frame(minWidth: 54, alignment: .trailing)
                        }
                        .frame(width: 240, alignment: .trailing)
                    }
                    settingRow(L10n.t("settings.appearance.rows")) {
                        Stepper(value: $configStore.config.appearance.maxRows, in: 1...5) {
                            Text(L10n.count(configStore.config.appearance.maxRows, key: "settings.appearance.rows.value"))
                                .monospacedDigit()
                                .frame(minWidth: 54, alignment: .trailing)
                        }
                        .frame(width: 240, alignment: .trailing)
                    }
                } else {
                    settingRow(L10n.t("settings.appearance.listWidth")) {
                        sliderWithValue(
                            value: $configStore.config.appearance.listWidth,
                            range: 320...720,
                            step: 10,
                            text: "\(Int(configStore.config.appearance.listWidth)) pt"
                        )
                    }
                }
                if configStore.config.appearance.contentMode == .windowThumbnail {
                    settingRow(L10n.t("settings.appearance.thumbnailWidth")) {
                        sliderWithValue(
                            value: $configStore.config.appearance.thumbnailWidth,
                            range: 100...280,
                            step: 2,
                            text: "\(Int(configStore.config.appearance.thumbnailWidth)) pt"
                        )
                    }
                } else {
                    settingRow(L10n.t("settings.appearance.iconSize")) {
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
                SettingsCard(title: L10n.t("settings.thumbnailPermission.cardTitle")) {
                    HStack(spacing: 10) {
                        Image(systemName: status.screenRecordingGranted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(status.screenRecordingGranted ? Color.green : Color.orange)
                            .font(.system(size: 15))
                        Text(status.screenRecordingGranted
                             ? L10n.t("settings.thumbnailPermission.granted")
                             : L10n.t("settings.thumbnailPermission.missing"))
                            .font(.system(size: 12.5))
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        if !status.screenRecordingGranted {
                            Button(L10n.t("common.requestPermission")) {
                                PermissionsManager.requestScreenRecordingIfNeeded()
                                status.screenRecordingGranted = PermissionsManager.isScreenRecordingGranted
                            }
                            Button(L10n.t("common.openSystemSettings")) {
                                PermissionsManager.openScreenRecordingSettings()
                            }
                        }
                    }
                    Text(L10n.t("settings.thumbnailPermission.restartNote"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            SettingsCard(title: L10n.t("settings.text.cardTitle")) {
                Toggle(L10n.t("settings.text.showTitles"), isOn: $configStore.config.appearance.showTitles)
                    .toggleStyle(.switch)
                Toggle(L10n.t("settings.text.showAppNames"), isOn: $configStore.config.appearance.showAppNames)
                    .toggleStyle(.switch)
                    .disabled(!configStore.config.appearance.showTitles)
                Toggle(L10n.t("settings.text.showHints"), isOn: $configStore.config.appearance.showHints)
                    .toggleStyle(.switch)
            }

            SettingsCard(title: L10n.t("settings.panel.cardTitle")) {
                settingRow(L10n.t("settings.panel.opacity")) {
                    sliderWithValue(
                        value: $configStore.config.appearance.backgroundOpacity,
                        range: 0.35...1.0,
                        step: 0.01,
                        text: "\(Int((configStore.config.appearance.backgroundOpacity * 100).rounded()))%"
                    )
                }
                settingRow(L10n.t("settings.panel.cornerRadius")) {
                    sliderWithValue(
                        value: $configStore.config.appearance.cornerRadius,
                        range: 8...32,
                        step: 1,
                        text: "\(Int(configStore.config.appearance.cornerRadius)) pt"
                    )
                }
                settingRow(L10n.t("settings.panel.animation")) {
                    sliderWithValue(
                        value: $configStore.config.appearance.animationSpeed,
                        range: 0...0.5,
                        step: 0.01,
                        text: L10n.t("settings.panel.animationValue", String(format: "%.2f", configStore.config.appearance.animationSpeed))
                    )
                }
                Text(L10n.t("settings.appearance.note"))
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
                Text(L10n.t("settings.gestures.listTitle"))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text(L10n.count(configStore.config.gestures.count, key: "settings.gestures.count"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(L10n.t("common.restoreDefaultGestures")) {
                    uiState.resetPrompt = .gestures
                }
                Button(L10n.t("settings.gestures.add")) {
                    addGesture()
                }
            }
            if configStore.config.gestures.isEmpty {
                Text(L10n.t("settings.gestures.empty"))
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
            Text(L10n.t("settings.gestures.note"))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var gestureEngineCard: some View {
        SettingsCard(title: L10n.t("settings.gestures.engine.title")) {
            HStack(alignment: .center, spacing: 10) {
                Circle()
                    .fill(gestureService.isRunning ? Color.green : Color.orange)
                    .frame(width: 9, height: 9)
                VStack(alignment: .leading, spacing: 3) {
                    if gestureService.isRunning {
                        Text(L10n.count(gestureService.deviceCount, key: "settings.gestures.engine.running"))
                            .font(.system(size: 13, weight: .medium))
                    } else {
                        Text(gestureService.lastError.map { L10n.t("settings.gestures.engine.notRunningWithError", $0) } ?? L10n.t("common.notRunning"))
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.orange)
                    }
                    Text(L10n.t(
                        "settings.gestures.engine.status",
                        String(gestureService.activeFingerCount),
                        gestureService.lastMatchDescription
                    ))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer()
                Button(L10n.t("common.restartEngine")) {
                    gestureService.stop()
                    gestureService.start()
                }
            }
            if let error = gestureService.lastError {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            Text(L10n.t("settings.gestures.engine.note"))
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
                Text(L10n.t("settings.gestures.systemConflict.title"))
                    .font(.system(size: 13, weight: .semibold))
                ForEach(conflictNotes, id: \.self) { note in
                    Text("· \(note)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(L10n.t("settings.gestures.systemConflict.note"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button(L10n.t("settings.gestures.systemConflict.openTrackpad")) {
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
            SettingsCard(title: L10n.t("settings.permissions.accessibility.title")) {
                HStack(spacing: 10) {
                    Image(systemName: status.accessibilityTrusted ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                        .foregroundStyle(status.accessibilityTrusted ? Color.green : Color.orange)
                        .font(.system(size: 16))
                    Text(status.accessibilityTrusted ? L10n.t("common.authorized") : L10n.t("common.notAuthorized"))
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Button(L10n.t("common.recheck")) {
                        status.accessibilityTrusted = PermissionsManager.isAccessibilityTrusted
                    }
                    Button(L10n.t("common.requestPermission")) {
                        PermissionsManager.promptAccessibilityIfNeeded()
                        status.accessibilityTrusted = PermissionsManager.isAccessibilityTrusted
                    }
                    Button(L10n.t("common.openSystemSettings")) {
                        PermissionsManager.openAccessibilitySettings()
                    }
                }
                Text(L10n.t("settings.permissions.accessibility.note"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            SettingsCard(title: L10n.t("settings.permissions.screenRecording.title")) {
                HStack(spacing: 10) {
                    Image(systemName: status.screenRecordingGranted ? "record.circle.fill" : "record.circle")
                        .foregroundStyle(status.screenRecordingGranted ? Color.green : Color.orange)
                        .font(.system(size: 16))
                    Text(status.screenRecordingGranted ? L10n.t("common.authorized") : L10n.t("common.notAuthorized"))
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Button(L10n.t("common.recheck")) {
                        status.screenRecordingGranted = PermissionsManager.isScreenRecordingGranted
                    }
                    Button(L10n.t("common.requestPermission")) {
                        PermissionsManager.requestScreenRecordingIfNeeded()
                        status.screenRecordingGranted = PermissionsManager.isScreenRecordingGranted
                    }
                    Button(L10n.t("common.openSystemSettings")) {
                        PermissionsManager.openScreenRecordingSettings()
                    }
                }
                Text(L10n.t("settings.permissions.screenRecording.note"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            SettingsCard(title: L10n.t("settings.permissions.engine.title")) {
                HStack(spacing: 10) {
                    Image(systemName: gestureService.isRunning ? "hand.draw.fill" : "hand.raised.slash")
                        .foregroundStyle(gestureService.isRunning ? Color.green : Color.orange)
                        .font(.system(size: 15))
                    Text(gestureService.isRunning
                         ? L10n.count(gestureService.deviceCount, key: "settings.permissions.engine.running")
                         : (gestureService.lastError ?? L10n.t("common.notRunning")))
                        .font(.system(size: 13, weight: .medium))
                    Spacer()
                    Button(L10n.t("common.restartEngine")) {
                        gestureService.stop()
                        gestureService.start()
                    }
                }
                Text(L10n.t("settings.permissions.engine.note"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            SettingsCard(title: L10n.t("settings.about.title")) {
                HStack(spacing: 10) {
                    Text(L10n.t("settings.about.version"))
                        .foregroundStyle(.secondary)
                    Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0")
                        .font(.system(size: 12, design: .monospaced))
                    Spacer()
                    Button(L10n.t("settings.about.showConfig")) {
                        NSWorkspace.shared.activateFileViewerSelecting([configStore.configFileURL])
                    }
                    Button(L10n.t("settings.about.reloadConfig")) {
                        configStore.reloadFromDisk()
                    }
                }
                Text(L10n.t("settings.about.note"))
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
                    Label(L10n.t("settings.gesture.conflict"), systemImage: "exclamationmark.triangle.fill")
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
                .help(L10n.t("settings.gesture.delete"))
            }

            Picker(L10n.t("settings.gesture.mode"), selection: $binding.mode) {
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
            Picker(L10n.t("settings.gesture.fingers"), selection: $binding.fingerCount) {
                ForEach(Array(3...5), id: \.self) { count in
                    Text(L10n.t("settings.gesture.fingers.value", String(count))).tag(count)
                }
            }
            .frame(width: 160)

            Picker(L10n.t("settings.gesture.direction"), selection: $binding.direction) {
                ForEach(SwipeDirection.allCases) { direction in
                    Label(direction.displayName, systemImage: direction.symbolName).tag(direction)
                }
            }
            .frame(width: 180)

            Spacer(minLength: 0)
        }

        Picker(L10n.t("settings.gesture.action"), selection: $binding.action) {
            ForEach(GestureAction.allCases) { action in
                Label(action.displayName, systemImage: action.symbolName).tag(action)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)

        LazyVGrid(columns: parameterColumns, alignment: .leading, spacing: 10) {
            parameterSlider(
                title: L10n.t("settings.gesture.triggerDistance", "\(Int((binding.distanceThreshold * 100).rounded()))%"),
                help: L10n.t("settings.gesture.triggerDistance.help"),
                value: $binding.distanceThreshold,
                range: 0.04...0.40,
                step: 0.01
            )
            parameterSlider(
                title: L10n.t("settings.gesture.minVelocity", String(format: "%.2f", binding.minimumVelocity)),
                help: L10n.t("settings.gesture.minVelocity.help"),
                value: $binding.minimumVelocity,
                range: 0...2.0,
                step: 0.05
            )
            parameterSlider(
                title: L10n.t("settings.gesture.cooldown", String(format: "%.1f", binding.cooldown)),
                help: L10n.t("settings.gesture.cooldown.help"),
                value: $binding.cooldown,
                range: 0.1...2.0,
                step: 0.1
            )
        }
    }

    @ViewBuilder
    private var swipeSwitcherSettings: some View {
        HStack(spacing: 12) {
            Picker(L10n.t("settings.gesture.fingers"), selection: $binding.fingerCount) {
                ForEach(Array(3...5), id: \.self) { count in
                    Text(L10n.t("settings.gesture.fingers.value", String(count))).tag(count)
                }
            }
            .frame(width: 160)
            Spacer(minLength: 0)
        }

        Text(L10n.t("settings.gesture.swipe.note"))
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

        LazyVGrid(columns: parameterColumns, alignment: .leading, spacing: 10) {
            parameterSlider(
                title: L10n.t("settings.gesture.activationDistance", "\(Int((binding.distanceThreshold * 100).rounded()))%"),
                help: L10n.t("settings.gesture.activationDistance.help"),
                value: $binding.distanceThreshold,
                range: 0.015...0.15,
                step: 0.005
            )
            parameterSlider(
                title: L10n.t("settings.gesture.stepDistance", "\(Int((binding.stepDistance * 100).rounded()))%"),
                help: L10n.t("settings.gesture.stepDistance.help"),
                value: $binding.stepDistance,
                range: 0.015...0.15,
                step: 0.005
            )
            parameterSlider(
                title: L10n.t("settings.gesture.minVelocityZero", String(format: "%.2f", binding.minimumVelocity)),
                help: L10n.t("settings.gesture.minVelocity.help"),
                value: $binding.minimumVelocity,
                range: 0...2.0,
                step: 0.05
            )
            parameterSlider(
                title: L10n.t("settings.gesture.cooldown", String(format: "%.1f", binding.cooldown)),
                help: L10n.t("settings.gesture.cooldownSwipe.help"),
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
