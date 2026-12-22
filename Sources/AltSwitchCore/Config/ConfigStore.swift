import Combine
import Foundation

private struct RecentState: Codable {
    var recentWindowIDs: [UInt32]
}

/// Persists `AppConfig` as pretty-printed JSON and exposes it as an observable object.
public final class ConfigStore: ObservableObject {
    @Published public var config: AppConfig {
        didSet {
            guard config != oldValue else { return }
            persist(config)
        }
    }

    public let directoryURL: URL
    public let configFileURL: URL
    public let stateFileURL: URL
    /// Non-nil when a broken config file had to be backed up and replaced by defaults.
    public let loadWarning: String?

    public init(directory: URL? = nil) {
        let resolvedDirectory = directory ?? Self.defaultDirectory()
        self.directoryURL = resolvedDirectory
        self.configFileURL = resolvedDirectory.appendingPathComponent("config.json")
        self.stateFileURL = resolvedDirectory.appendingPathComponent("state.json")

        let loaded = Self.loadConfig(from: resolvedDirectory.appendingPathComponent("config.json"))
        self.config = loaded.config
        self.loadWarning = loaded.warning

        if loaded.needsWrite {
            persist(loaded.config)
        }
    }

    public static func defaultDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("AltSwitch", isDirectory: true)
    }

    public func resetToDefaults() {
        config = .default
    }

    public func reloadFromDisk() {
        let loaded = Self.loadConfig(from: configFileURL)
        if loaded.needsWrite {
            persist(loaded.config)
        }
        config = loaded.config
    }

    public func loadRecentWindowIDs() -> [UInt32] {
        guard let data = try? Data(contentsOf: stateFileURL),
              let state = try? JSONDecoder().decode(RecentState.self, from: data) else {
            return []
        }
        return state.recentWindowIDs
    }

    public func saveRecentWindowIDs(_ ids: [UInt32]) {
        do {
            try ensureDirectory()
            let data = try JSONEncoder().encode(RecentState(recentWindowIDs: ids))
            try data.write(to: stateFileURL, options: .atomic)
        } catch {
            // MRU persistence is a convenience; failing to save it must never crash the app.
        }
    }

    // MARK: - Private

    private static func loadConfig(from url: URL) -> (config: AppConfig, warning: String?, needsWrite: Bool) {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: url.path) else {
            return (AppConfig.default, nil, true)
        }
        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode(AppConfig.self, from: data)
            let sanitized = decoded.sanitized()
            return (sanitized, nil, sanitized != decoded)
        } catch {
            let backupURL = url.deletingLastPathComponent()
                .appendingPathComponent("config.invalid-\(Int(Date().timeIntervalSince1970)).json")
            try? fileManager.moveItem(at: url, to: backupURL)
            let warning = "配置文件无法读取，原文件已备份为 \(backupURL.lastPathComponent)，当前已恢复默认设置。"
            return (AppConfig.default, warning, true)
        }
    }

    private func persist(_ config: AppConfig) {
        do {
            try ensureDirectory()
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            let data = try encoder.encode(config)
            try data.write(to: configFileURL, options: .atomic)
        } catch {
            NSLog("[AltSwitch] Failed to save config: \(error.localizedDescription)")
        }
    }

    private func ensureDirectory() throws {
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
    }
}
