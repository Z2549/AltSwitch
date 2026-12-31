import Foundation

// MARK: - Appearance

public enum ThemeOption: String, Codable, CaseIterable, Identifiable {
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system: return L10n.t("theme.system")
        case .light: return L10n.t("theme.light")
        case .dark: return L10n.t("theme.dark")
        }
    }
}

public enum SwitcherLayout: String, Codable, CaseIterable, Identifiable {
    case grid
    case list

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .grid: return L10n.t("layout.grid")
        case .list: return L10n.t("layout.list")
        }
    }
}

public enum PanelPosition: String, Codable, CaseIterable, Identifiable {
    case center
    case top
    case bottom

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .center: return L10n.t("position.center")
        case .top: return L10n.t("position.top")
        case .bottom: return L10n.t("position.bottom")
        }
    }
}

public enum SwitcherContentMode: String, Codable, CaseIterable, Identifiable {
    case appIcon
    case windowThumbnail

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .appIcon: return L10n.t("content.appIcon")
        case .windowThumbnail: return L10n.t("content.windowThumbnail")
        }
    }
}

public struct AppearanceConfig: Codable, Equatable {
    public var theme: ThemeOption
    public var layout: SwitcherLayout
    public var contentMode: SwitcherContentMode
    public var thumbnailWidth: Double
    public var columns: Int
    public var maxRows: Int
    public var iconSize: Double
    public var showTitles: Bool
    public var showAppNames: Bool
    public var backgroundOpacity: Double
    public var cornerRadius: Double
    public var panelPosition: PanelPosition
    public var listWidth: Double
    public var showHints: Bool
    public var animationSpeed: Double

    public init(
        theme: ThemeOption = .system,
        layout: SwitcherLayout = .grid,
        contentMode: SwitcherContentMode = .appIcon,
        thumbnailWidth: Double = 160,
        columns: Int = 4,
        maxRows: Int = 3,
        iconSize: Double = 72,
        showTitles: Bool = true,
        showAppNames: Bool = false,
        backgroundOpacity: Double = 0.86,
        cornerRadius: Double = 20,
        panelPosition: PanelPosition = .center,
        listWidth: Double = 460,
        showHints: Bool = true,
        animationSpeed: Double = 0.12
    ) {
        self.theme = theme
        self.layout = layout
        self.contentMode = contentMode
        self.thumbnailWidth = thumbnailWidth
        self.columns = columns
        self.maxRows = maxRows
        self.iconSize = iconSize
        self.showTitles = showTitles
        self.showAppNames = showAppNames
        self.backgroundOpacity = backgroundOpacity
        self.cornerRadius = cornerRadius
        self.panelPosition = panelPosition
        self.listWidth = listWidth
        self.showHints = showHints
        self.animationSpeed = animationSpeed
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppearanceConfig()
        theme = (try? c.decodeIfPresent(ThemeOption.self, forKey: .theme)) ?? d.theme
        layout = (try? c.decodeIfPresent(SwitcherLayout.self, forKey: .layout)) ?? d.layout
        contentMode = (try? c.decodeIfPresent(SwitcherContentMode.self, forKey: .contentMode)) ?? d.contentMode
        thumbnailWidth = (try? c.decodeIfPresent(Double.self, forKey: .thumbnailWidth)) ?? d.thumbnailWidth
        columns = (try? c.decodeIfPresent(Int.self, forKey: .columns)) ?? d.columns
        maxRows = (try? c.decodeIfPresent(Int.self, forKey: .maxRows)) ?? d.maxRows
        iconSize = (try? c.decodeIfPresent(Double.self, forKey: .iconSize)) ?? d.iconSize
        showTitles = (try? c.decodeIfPresent(Bool.self, forKey: .showTitles)) ?? d.showTitles
        showAppNames = (try? c.decodeIfPresent(Bool.self, forKey: .showAppNames)) ?? d.showAppNames
        backgroundOpacity = (try? c.decodeIfPresent(Double.self, forKey: .backgroundOpacity)) ?? d.backgroundOpacity
        cornerRadius = (try? c.decodeIfPresent(Double.self, forKey: .cornerRadius)) ?? d.cornerRadius
        panelPosition = (try? c.decodeIfPresent(PanelPosition.self, forKey: .panelPosition)) ?? d.panelPosition
        listWidth = (try? c.decodeIfPresent(Double.self, forKey: .listWidth)) ?? d.listWidth
        showHints = (try? c.decodeIfPresent(Bool.self, forKey: .showHints)) ?? d.showHints
        animationSpeed = (try? c.decodeIfPresent(Double.self, forKey: .animationSpeed)) ?? d.animationSpeed
    }
}

// MARK: - Switcher behavior

public struct SwitcherConfig: Codable, Equatable {
    public var includeMinimizedWindows: Bool
    public var wrapSelection: Bool
    public var confirmOnModifierRelease: Bool

    public init(
        includeMinimizedWindows: Bool = true,
        wrapSelection: Bool = true,
        confirmOnModifierRelease: Bool = true
    ) {
        self.includeMinimizedWindows = includeMinimizedWindows
        self.wrapSelection = wrapSelection
        self.confirmOnModifierRelease = confirmOnModifierRelease
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = SwitcherConfig()
        includeMinimizedWindows = (try? c.decodeIfPresent(Bool.self, forKey: .includeMinimizedWindows)) ?? d.includeMinimizedWindows
        wrapSelection = (try? c.decodeIfPresent(Bool.self, forKey: .wrapSelection)) ?? d.wrapSelection
        confirmOnModifierRelease = (try? c.decodeIfPresent(Bool.self, forKey: .confirmOnModifierRelease)) ?? d.confirmOnModifierRelease
    }
}

// MARK: - Hotkey

public struct HotkeyModifiers: OptionSet, Codable, Hashable {
    public let rawValue: UInt32

    public init(rawValue: UInt32) {
        self.rawValue = rawValue
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        rawValue = (try? container.decode(UInt32.self)) ?? HotkeyModifiers.option.rawValue
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    /// Values match Carbon's modifier masks.
    public static let command = HotkeyModifiers(rawValue: 0x0100)
    public static let shift = HotkeyModifiers(rawValue: 0x0200)
    public static let option = HotkeyModifiers(rawValue: 0x0800)
    public static let control = HotkeyModifiers(rawValue: 0x1000)

    public var displayString: String {
        var result = ""
        if contains(.control) { result += "⌃" }
        if contains(.option) { result += "⌥" }
        if contains(.shift) { result += "⇧" }
        if contains(.command) { result += "⌘" }
        return result
    }

    public var hasNonShiftModifier: Bool {
        contains(.command) || contains(.option) || contains(.control)
    }
}

public struct HotkeyConfig: Codable, Equatable {
    public var keyCode: UInt32
    public var keyLabel: String
    public var modifiers: HotkeyModifiers

    public init(keyCode: UInt32 = 48, keyLabel: String = "Tab", modifiers: HotkeyModifiers = .option) {
        self.keyCode = keyCode
        self.keyLabel = keyLabel
        self.modifiers = modifiers
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = HotkeyConfig()
        keyCode = (try? c.decodeIfPresent(UInt32.self, forKey: .keyCode)) ?? d.keyCode
        keyLabel = (try? c.decodeIfPresent(String.self, forKey: .keyLabel)) ?? d.keyLabel
        modifiers = (try? c.decodeIfPresent(HotkeyModifiers.self, forKey: .modifiers)) ?? d.modifiers
    }

    public var displayString: String {
        modifiers.displayString + keyLabel
    }
}

// MARK: - Gestures

public enum SwipeDirection: String, Codable, CaseIterable, Identifiable {
    case up
    case down
    case left
    case right

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .up: return L10n.t("direction.up")
        case .down: return L10n.t("direction.down")
        case .left: return L10n.t("direction.left")
        case .right: return L10n.t("direction.right")
        }
    }

    public var symbolName: String {
        switch self {
        case .up: return "arrow.up"
        case .down: return "arrow.down"
        case .left: return "arrow.left"
        case .right: return "arrow.right"
        }
    }

    public var isVertical: Bool {
        self == .up || self == .down
    }
}

public enum GestureAction: String, Codable, CaseIterable, Identifiable {
    case minimizeWindow
    case missionControl
    case appExpose
    case showDesktop
    case openSwitcher
    case nextWindow
    case previousWindow

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .minimizeWindow: return L10n.t("action.minimizeWindow")
        case .missionControl: return L10n.t("action.missionControl")
        case .appExpose: return L10n.t("action.appExpose")
        case .showDesktop: return L10n.t("action.showDesktop")
        case .openSwitcher: return L10n.t("action.openSwitcher")
        case .nextWindow: return L10n.t("action.nextWindow")
        case .previousWindow: return L10n.t("action.previousWindow")
        }
    }

    public var symbolName: String {
        switch self {
        case .minimizeWindow: return "minus.square"
        case .missionControl: return "rectangle.3.group"
        case .appExpose: return "square.on.square.dashed"
        case .showDesktop: return "desktopcomputer"
        case .openSwitcher: return "rectangle.stack"
        case .nextWindow: return "arrow.right.square"
        case .previousWindow: return "arrow.left.square"
        }
    }
}

public enum GestureMode: String, Codable, CaseIterable, Identifiable {
    case action
    case swipeSwitcher

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .action: return L10n.t("gestureMode.action")
        case .swipeSwitcher: return L10n.t("gestureMode.swipeSwitcher")
        }
    }
}

public struct GestureBinding: Codable, Equatable, Identifiable {
    public var id: UUID
    public var isEnabled: Bool
    public var mode: GestureMode
    public var fingerCount: Int
    /// Used by `.action` mode. In `.swipeSwitcher` mode the gesture responds to both horizontal directions.
    public var direction: SwipeDirection
    /// Used by `.action` mode.
    public var action: GestureAction
    /// In `.action` mode: normalized travel required to fire.
    /// In `.swipeSwitcher` mode: normalized horizontal travel required to open the switcher.
    public var distanceThreshold: Double
    /// Normalized units per second. 0 disables the speed check.
    public var minimumVelocity: Double
    /// Seconds to wait after ending before the same trackpad can start again.
    public var cooldown: Double
    /// In `.swipeSwitcher` mode: normalized horizontal travel per selection step.
    public var stepDistance: Double

    public init(
        id: UUID = UUID(),
        isEnabled: Bool = true,
        mode: GestureMode = .action,
        fingerCount: Int = 3,
        direction: SwipeDirection = .down,
        action: GestureAction = .minimizeWindow,
        distanceThreshold: Double = 0.12,
        minimumVelocity: Double = 0.25,
        cooldown: Double = 0.6,
        stepDistance: Double = 0.05
    ) {
        self.id = id
        self.isEnabled = isEnabled
        self.mode = mode
        self.fingerCount = fingerCount
        self.direction = direction
        self.action = action
        self.distanceThreshold = distanceThreshold
        self.minimumVelocity = minimumVelocity
        self.cooldown = cooldown
        self.stepDistance = stepDistance
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = GestureBinding()
        id = (try? c.decodeIfPresent(UUID.self, forKey: .id)) ?? d.id
        isEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .isEnabled)) ?? d.isEnabled
        mode = (try? c.decodeIfPresent(GestureMode.self, forKey: .mode)) ?? d.mode
        fingerCount = (try? c.decodeIfPresent(Int.self, forKey: .fingerCount)) ?? d.fingerCount
        direction = (try? c.decodeIfPresent(SwipeDirection.self, forKey: .direction)) ?? d.direction
        action = (try? c.decodeIfPresent(GestureAction.self, forKey: .action)) ?? d.action
        distanceThreshold = (try? c.decodeIfPresent(Double.self, forKey: .distanceThreshold)) ?? d.distanceThreshold
        minimumVelocity = (try? c.decodeIfPresent(Double.self, forKey: .minimumVelocity)) ?? d.minimumVelocity
        cooldown = (try? c.decodeIfPresent(Double.self, forKey: .cooldown)) ?? d.cooldown
        stepDistance = (try? c.decodeIfPresent(Double.self, forKey: .stepDistance)) ?? d.stepDistance
    }

    public static let defaultMinimizeID = UUID(uuidString: "A11CE000-0000-4000-8000-000000000001")!
    public static let defaultMissionControlID = UUID(uuidString: "A11CE000-0000-4000-8000-000000000002")!
    public static let defaultSwipeSwitcherID = UUID(uuidString: "A11CE000-0000-4000-8000-000000000003")!

    public static var swipeSwitcherDefault: GestureBinding {
        GestureBinding(
            id: defaultSwipeSwitcherID,
            mode: .swipeSwitcher,
            fingerCount: 3,
            direction: .right,
            action: .openSwitcher,
            distanceThreshold: 0.03,
            minimumVelocity: 0,
            cooldown: 0.35,
            stepDistance: 0.05
        )
    }

    public static var defaults: [GestureBinding] {
        [
            GestureBinding(
                id: defaultMinimizeID,
                fingerCount: 3,
                direction: .down,
                action: .minimizeWindow
            ),
            GestureBinding(
                id: defaultMissionControlID,
                fingerCount: 3,
                direction: .up,
                action: .missionControl
            ),
            swipeSwitcherDefault,
        ]
    }

    public var gestureKey: String {
        if mode == .swipeSwitcher {
            return "\(fingerCount)-horizontal"
        }
        return "\(fingerCount)-\(direction.rawValue)"
    }

    public var gestureDisplayName: String {
        if mode == .swipeSwitcher {
            return L10n.t("gesture.display.swipe", String(fingerCount))
        }
        return L10n.t("gesture.display.directional", String(fingerCount), direction.displayName)
    }
}

// MARK: - Root config

public struct AppConfig: Codable, Equatable {
    public static let currentSchemaVersion = 2

    public var schemaVersion: Int
    public var language: AppLanguage
    public var showMenuBarIcon: Bool
    public var switcher: SwitcherConfig
    public var appearance: AppearanceConfig
    public var hotkey: HotkeyConfig
    public var gestures: [GestureBinding]

    public init(
        schemaVersion: Int = AppConfig.currentSchemaVersion,
        language: AppLanguage = .system,
        showMenuBarIcon: Bool = true,
        switcher: SwitcherConfig = SwitcherConfig(),
        appearance: AppearanceConfig = AppearanceConfig(),
        hotkey: HotkeyConfig = HotkeyConfig(),
        gestures: [GestureBinding] = GestureBinding.defaults
    ) {
        self.schemaVersion = schemaVersion
        self.language = language
        self.showMenuBarIcon = showMenuBarIcon
        self.switcher = switcher
        self.appearance = appearance
        self.hotkey = hotkey
        self.gestures = gestures
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppConfig()
        // Configs created before schemaVersion existed are treated as version 1 so they get migrations.
        schemaVersion = (try? c.decodeIfPresent(Int.self, forKey: .schemaVersion)) ?? 1
        language = (try? c.decodeIfPresent(AppLanguage.self, forKey: .language)) ?? d.language
        showMenuBarIcon = (try? c.decodeIfPresent(Bool.self, forKey: .showMenuBarIcon)) ?? d.showMenuBarIcon
        switcher = (try? c.decodeIfPresent(SwitcherConfig.self, forKey: .switcher)) ?? d.switcher
        appearance = (try? c.decodeIfPresent(AppearanceConfig.self, forKey: .appearance)) ?? d.appearance
        hotkey = (try? c.decodeIfPresent(HotkeyConfig.self, forKey: .hotkey)) ?? d.hotkey
        gestures = (try? c.decodeIfPresent([GestureBinding].self, forKey: .gestures)) ?? d.gestures
    }

    public static var `default`: AppConfig {
        AppConfig()
    }

    /// Clamps every value into a safe range so hand-edited config files cannot break the UI.
    public func sanitized() -> AppConfig {
        let previousSchemaVersion = schemaVersion
        var copy = self
        copy.schemaVersion = AppConfig.currentSchemaVersion
        copy.appearance.columns = min(max(copy.appearance.columns, 2), 8)
        copy.appearance.maxRows = min(max(copy.appearance.maxRows, 1), 5)
        copy.appearance.iconSize = min(max(copy.appearance.iconSize, 40), 128)
        copy.appearance.thumbnailWidth = min(max(copy.appearance.thumbnailWidth, 100), 280)
        copy.appearance.backgroundOpacity = min(max(copy.appearance.backgroundOpacity, 0.35), 1.0)
        copy.appearance.cornerRadius = min(max(copy.appearance.cornerRadius, 8), 32)
        copy.appearance.listWidth = min(max(copy.appearance.listWidth, 320), 720)
        copy.appearance.animationSpeed = min(max(copy.appearance.animationSpeed, 0), 0.5)

        if !copy.hotkey.modifiers.hasNonShiftModifier {
            copy.hotkey.modifiers = .option
        }
        if copy.hotkey.keyLabel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            copy.hotkey.keyLabel = "Tab"
        }

        for index in copy.gestures.indices {
            copy.gestures[index].fingerCount = min(max(copy.gestures[index].fingerCount, 3), 5)
            copy.gestures[index].stepDistance = min(max(copy.gestures[index].stepDistance, 0.015), 0.15)
            copy.gestures[index].minimumVelocity = min(max(copy.gestures[index].minimumVelocity, 0), 3.0)
            copy.gestures[index].cooldown = min(max(copy.gestures[index].cooldown, 0.1), 2.0)
            if copy.gestures[index].mode == .swipeSwitcher {
                copy.gestures[index].distanceThreshold = min(max(copy.gestures[index].distanceThreshold, 0.015), 0.15)
            } else {
                copy.gestures[index].distanceThreshold = min(max(copy.gestures[index].distanceThreshold, 0.04), 0.40)
            }
        }

        // Schema 1 -> 2: add the follow-the-fingers horizontal switcher gesture once.
        if previousSchemaVersion < 2, !copy.gestures.contains(where: { $0.mode == .swipeSwitcher }) {
            copy.gestures.append(GestureBinding.swipeSwitcherDefault)
        }
        return copy
    }

    /// IDs of enabled bindings that cannot all take effect.
    /// Duplicate action gestures: first wins. Duplicate horizontal switchers: first wins.
    /// A horizontal switcher claims left/right for its finger count, so horizontal action
    /// bindings on the same finger count conflict with it (the switcher wins at runtime).
    public var conflictingGestureBindingIDs: Set<UUID> {
        var conflicts = Set<UUID>()
        let enabled = gestures.filter(\.isEnabled)

        var actionsByKey: [String: [UUID]] = [:]
        for binding in enabled where binding.mode == .action {
            actionsByKey["\(binding.fingerCount)-\(binding.direction.rawValue)", default: []].append(binding.id)
        }
        for ids in actionsByKey.values where ids.count > 1 {
            conflicts.formUnion(ids)
        }

        var switchersByFingers: [Int: [UUID]] = [:]
        for binding in enabled where binding.mode == .swipeSwitcher {
            switchersByFingers[binding.fingerCount, default: []].append(binding.id)
        }
        for ids in switchersByFingers.values where ids.count > 1 {
            conflicts.formUnion(ids)
        }

        let claimedFingers = Set(switchersByFingers.keys)
        for binding in enabled where binding.mode == .action && !binding.direction.isVertical && claimedFingers.contains(binding.fingerCount) {
            conflicts.insert(binding.id)
            conflicts.formUnion(switchersByFingers[binding.fingerCount] ?? [])
        }
        return conflicts
    }
}
