import Foundation
import Testing
@testable import AltSwitchCore

private func makeTemporaryDirectory() -> URL {
    URL(fileURLWithPath: NSTemporaryDirectory())
        .appendingPathComponent("AltSwitchTests-\(UUID().uuidString)", isDirectory: true)
}

@Suite("Config")
struct ConfigTests {
    @Test func defaultsContainRequestedGestures() {
        let config = AppConfig.default
        #expect(config.schemaVersion == 2)
        #expect(config.language == .system)
        #expect(config.gestures.count == 3)
        #expect(config.gestures[0].fingerCount == 3)
        #expect(config.gestures[0].direction == .down)
        #expect(config.gestures[0].action == .minimizeWindow)
        #expect(config.gestures[1].fingerCount == 3)
        #expect(config.gestures[1].direction == .up)
        #expect(config.gestures[1].action == .missionControl)
        #expect(config.gestures[2].id == GestureBinding.defaultSwipeSwitcherID)
        #expect(config.gestures[2].mode == .swipeSwitcher)
        #expect(config.gestures[2].fingerCount == 3)
        #expect(config.gestures[2].distanceThreshold == 0.03)
        #expect(config.gestures[2].stepDistance == 0.05)
        #expect(config.gestures[2].cooldown == 0.35)
        let swipeName = config.gestures[2].gestureDisplayName
        #expect(swipeName == L10n.localized("gesture.display.swipe", language: "en", "3")
            || swipeName == L10n.localized("gesture.display.swipe", language: "zh-Hans", "3"))
        #expect(config.hotkey.displayString == "⌥Tab")
        #expect(config.conflictingGestureBindingIDs.isEmpty)
    }

    @Test func configStoreRoundTrip() throws {
        let directory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let store = ConfigStore(directory: directory)
        #expect(store.loadWarning == nil)
        #expect(FileManager.default.fileExists(atPath: store.configFileURL.path))

        store.config.language = .english
        store.config.appearance.layout = .list
        store.config.appearance.iconSize = 96
        store.config.appearance.contentMode = .windowThumbnail
        store.config.appearance.thumbnailWidth = 220
        store.config.switcher.includeMinimizedWindows = false
        store.config.hotkey = HotkeyConfig(keyCode: 49, keyLabel: "Space", modifiers: [.control, .option])
        store.config.gestures.append(GestureBinding(fingerCount: 4, direction: .left, action: .previousWindow))

        let reloaded = ConfigStore(directory: directory)
        #expect(reloaded.loadWarning == nil)
        #expect(reloaded.config == store.config)
        #expect(reloaded.config.language == .english)
        #expect(reloaded.config.appearance.layout == .list)
        #expect(reloaded.config.appearance.iconSize == 96)
        #expect(reloaded.config.appearance.contentMode == .windowThumbnail)
        #expect(reloaded.config.appearance.thumbnailWidth == 220)
        #expect(reloaded.config.switcher.includeMinimizedWindows == false)
        #expect(reloaded.config.hotkey.displayString == "⌃⌥Space")
        #expect(reloaded.config.gestures.count == 4)
    }

    @Test func missingKeysFallBackToDefaults() throws {
        let directory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let json = """
        {"appearance": {"iconSize": 80}, "gestures": [{"direction": "down", "action": "minimizeWindow"}]}
        """
        try Data(json.utf8).write(to: directory.appendingPathComponent("config.json"))
        let store = ConfigStore(directory: directory)
        #expect(store.loadWarning == nil)
        #expect(store.config.appearance.iconSize == 80)
        #expect(store.config.language == .system)
        #expect(store.config.appearance.columns == AppearanceConfig().columns)
        // Older config files without contentMode keep the app-icon switcher.
        #expect(store.config.appearance.contentMode == .appIcon)
        #expect(store.config.appearance.thumbnailWidth == 160)
        // Missing schemaVersion is treated as legacy schema 1, so the horizontal
        // follow-the-fingers switcher is appended once.
        #expect(store.config.gestures.count == 2)
        #expect(store.config.gestures[0].fingerCount == 3)
        #expect(store.config.gestures[0].mode == .action)
        #expect(store.config.gestures[0].isEnabled)
        #expect(store.config.gestures[1].mode == .swipeSwitcher)
        #expect(store.config.gestures[1].id == GestureBinding.defaultSwipeSwitcherID)
        #expect(store.config.hotkey == HotkeyConfig())
    }

    @Test func schema1ConfigMigratesWithSwipeSwitcherExactlyOnce() throws {
        struct LegacyConfig: Encodable {
            let schemaVersion: Int
            let gestures: [GestureBinding]
        }
        let directory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let legacy = LegacyConfig(
            schemaVersion: 1,
            gestures: [
                GestureBinding(id: GestureBinding.defaultMinimizeID, fingerCount: 3, direction: .down, action: .minimizeWindow),
                GestureBinding(id: GestureBinding.defaultMissionControlID, fingerCount: 3, direction: .up, action: .missionControl),
                GestureBinding(fingerCount: 4, direction: .left, action: .previousWindow),
            ]
        )
        try JSONEncoder().encode(legacy).write(to: directory.appendingPathComponent("config.json"))

        let store = ConfigStore(directory: directory)
        #expect(store.config.schemaVersion == 2)
        #expect(store.config.gestures.count == 4)
        #expect(store.config.gestures.filter { $0.mode == .swipeSwitcher }.count == 1)
        #expect(store.config.gestures.last?.id == GestureBinding.defaultSwipeSwitcherID)

        // Reloading must not append a duplicate.
        let reloaded = ConfigStore(directory: directory)
        #expect(reloaded.config.gestures.count == 4)
    }

    @Test func invalidJSONIsBackedUpAndDefaultsRestored() throws {
        let directory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let configURL = directory.appendingPathComponent("config.json")
        try Data("{ this is not json".utf8).write(to: configURL)
        let store = ConfigStore(directory: directory)
        #expect(store.loadWarning != nil)
        #expect(store.config == AppConfig.default)
        let files = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        #expect(files.contains { $0.hasPrefix("config.invalid-") })
    }

    @Test func sanitizedClampsOutOfRangeValues() {
        var config = AppConfig.default
        config.appearance.columns = 99
        config.appearance.iconSize = 5
        config.appearance.thumbnailWidth = 999
        config.appearance.backgroundOpacity = 3
        config.appearance.listWidth = 10
        config.hotkey.modifiers = [.shift]
        config.gestures = [
            GestureBinding(fingerCount: 9, direction: .up, action: .missionControl, distanceThreshold: 0.9, minimumVelocity: -2, cooldown: 0),
        ]
        let sanitized = config.sanitized()
        #expect(sanitized.appearance.columns == 8)
        #expect(sanitized.appearance.iconSize == 40)
        #expect(sanitized.appearance.thumbnailWidth == 280)
        #expect(sanitized.appearance.backgroundOpacity == 1.0)
        #expect(sanitized.appearance.listWidth == 320)
        #expect(sanitized.hotkey.modifiers == .option)
        #expect(sanitized.gestures[0].fingerCount == 5)
        #expect(sanitized.gestures[0].distanceThreshold == 0.40)
        #expect(sanitized.gestures[0].minimumVelocity == 0)
        #expect(sanitized.gestures[0].cooldown == 0.1)
    }

    @Test func conflictDetectionMarksBothBindings() {
        var config = AppConfig.default
        config.gestures.append(GestureBinding(fingerCount: 3, direction: .down, action: .showDesktop))
        var disabledDuplicate = GestureBinding(fingerCount: 3, direction: .up, action: .appExpose)
        disabledDuplicate.isEnabled = false
        config.gestures.append(disabledDuplicate)
        let conflicts = config.conflictingGestureBindingIDs
        #expect(conflicts.count == 2)
        #expect(conflicts.contains(GestureBinding.defaultMinimizeID))
        #expect(conflicts.contains(config.gestures[3].id))
        #expect(!conflicts.contains(GestureBinding.defaultSwipeSwitcherID))
    }

    @Test func horizontalActionConflictsWithSwipeSwitcherOnSameFingerCount() {
        var config = AppConfig.default
        let horizontalAction = GestureBinding(fingerCount: 3, direction: .right, action: .nextWindow)
        config.gestures.append(horizontalAction)
        let conflicts = config.conflictingGestureBindingIDs
        #expect(conflicts.contains(GestureBinding.defaultSwipeSwitcherID))
        #expect(conflicts.contains(horizontalAction.id))
        #expect(!conflicts.contains(GestureBinding.defaultMinimizeID))
        #expect(!conflicts.contains(GestureBinding.defaultMissionControlID))

        // A four-finger horizontal action does not conflict with the three-finger switcher.
        let fourFingerAction = GestureBinding(fingerCount: 4, direction: .right, action: .nextWindow)
        config.gestures.append(fourFingerAction)
        let updated = config.conflictingGestureBindingIDs
        #expect(!updated.contains(fourFingerAction.id))
    }

    @Test func duplicateSwipeSwitcherBindingsAreMarked() {
        var config = AppConfig.default
        let duplicate = GestureBinding(mode: .swipeSwitcher, fingerCount: 3, action: .openSwitcher)
        config.gestures.append(duplicate)
        let conflicts = config.conflictingGestureBindingIDs
        #expect(conflicts.contains(GestureBinding.defaultSwipeSwitcherID))
        #expect(conflicts.contains(duplicate.id))
    }

    @Test func sanitizedClampsSwipeSwitcherParameters() {
        var config = AppConfig.default
        config.gestures = [
            GestureBinding(
                mode: .swipeSwitcher,
                fingerCount: 3,
                action: .openSwitcher,
                distanceThreshold: 0.9,
                minimumVelocity: 5,
                cooldown: 9,
                stepDistance: 0.001
            ),
        ]
        let sanitized = config.sanitized()
        #expect(sanitized.gestures[0].distanceThreshold == 0.15)
        #expect(sanitized.gestures[0].stepDistance == 0.015)
        #expect(sanitized.gestures[0].minimumVelocity == 3.0)
        #expect(sanitized.gestures[0].cooldown == 2.0)
        // Schema 2 configs are not migrated again.
        #expect(sanitized.gestures.count == 1)
    }

    @Test func recentWindowIDsPersistence() {
        let directory = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = ConfigStore(directory: directory)
        #expect(store.loadRecentWindowIDs() == [])
        store.saveRecentWindowIDs([42, 7, 99])
        #expect(store.loadRecentWindowIDs() == [42, 7, 99])
    }
}

@Suite("MRUTracker")
struct MRUTrackerTests {
    @Test func touchMovesToFrontAndDeduplicates() {
        var mru = MRUTracker()
        mru.touch(1)
        mru.touch(2)
        mru.touch(3)
        #expect(mru.recency == [3, 2, 1])
        mru.touch(1)
        #expect(mru.recency == [1, 3, 2])
        mru.touch(1)
        #expect(mru.recency == [1, 3, 2])
    }

    @Test func capacityDropsOldest() {
        var mru = MRUTracker(capacity: 3)
        for id: UInt32 in 1...5 { mru.touch(id) }
        #expect(mru.recency == [5, 4, 3])
    }

    @Test func orderedUsesRecencyThenFallbackThenRemainder() {
        var mru = MRUTracker(ids: [30, 10])
        let items = [10, 20, 30, 40]
        let ordered = mru.ordered(items, fallbackIDs: [40, 20]) { UInt32($0) }
        #expect(ordered == [30, 10, 40, 20])
        mru.remove([30])
        let afterRemoval = mru.ordered(items, fallbackIDs: [40, 20]) { UInt32($0) }
        #expect(afterRemoval == [10, 40, 20, 30])
    }
}
