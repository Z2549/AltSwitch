import Foundation

public enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case system
    case simplifiedChinese = "zh-Hans"
    case english = "en"
    case traditionalChinese = "zh-Hant"
    case japanese = "ja"
    case korean = "ko"
    case german = "de"
    case french = "fr"
    case spanish = "es"

    public var id: String { rawValue }

    /// Localization code for explicit languages; nil for `.system`.
    public var languageCode: String? {
        self == .system ? nil : rawValue
    }

    /// All localization codes that have `.lproj` resources (excluding `.system`).
    public static let supportedCodes = ["en", "zh-Hans", "zh-Hant", "ja", "ko", "de", "fr", "es"]

    public var displayName: String {
        switch self {
        case .system:
            return L10n.t("language.system")
        case .simplifiedChinese:
            return "简体中文"
        case .english:
            return "English"
        case .traditionalChinese:
            return "繁體中文"
        case .japanese:
            return "日本語"
        case .korean:
            return "한국어"
        case .german:
            return "Deutsch"
        case .french:
            return "Français"
        case .spanish:
            return "Español"
        }
    }
}

/// Central localization helper. All UI strings live in the AltSwitchCore resource bundle
/// (`en.lproj` / `zh-Hans.lproj`) so the app, CLI probe, and tests share one source of truth.
public enum L10n {
    /// Set at launch and whenever the user changes the language setting.
    public static var language: AppLanguage = .system

    public static func resolvedLanguageCode() -> String {
        if let explicit = language.languageCode {
            return explicit
        }
        return resolvedLanguageCode(forPreferred: Locale.preferredLanguages.first ?? "en")
    }

    /// Maps a system preferred-language tag (e.g. "zh-Hant-TW", "ja-JP", "de-AT") to a supported
    /// localization code. Unsupported languages fall back to English.
    public static func resolvedLanguageCode(forPreferred preferred: String) -> String {
        let normalized = preferred.lowercased().replacingOccurrences(of: "_", with: "-")
        let parts = normalized.split(separator: "-").map(String.init)
        let primary = parts.first ?? normalized
        switch primary {
        case "zh":
            if parts.contains("hant") || parts.contains("tw") || parts.contains("hk") || parts.contains("mo") {
                return "zh-Hant"
            }
            return "zh-Hans"
        case "ja":
            return "ja"
        case "ko":
            return "ko"
        case "de":
            return "de"
        case "fr":
            return "fr"
        case "es":
            return "es"
        default:
            return "en"
        }
    }

    /// Looks up a localized format string and applies optional format arguments.
    public static func t(_ key: String, _ args: CVarArg...) -> String {
        let code = resolvedLanguageCode()
        let format = string(forKey: key, languageCode: code)
        guard !args.isEmpty else { return format }
        return String(format: format, locale: Locale(identifier: code), arguments: args)
    }

    /// Explicit-language lookup that does not depend on the global language setting (useful for tests/tools).
    public static func localized(_ key: String, language code: String, _ args: CVarArg...) -> String {
        let format = string(forKey: key, languageCode: code)
        guard !args.isEmpty else { return format }
        return String(format: format, locale: Locale(identifier: code), arguments: args)
    }

    /// Convenience for count-dependent strings stored as `<base>.one` and `<base>.other`.
    public static func count(_ value: Int, key base: String) -> String {
        t(value == 1 ? "\(base).one" : "\(base).other", String(value))
    }

    public static func string(forKey key: String, languageCode: String) -> String {
        if let localized = lookup(key, in: languageCode) {
            return localized
        }
        if languageCode != "en", let fallback = lookup(key, in: "en") {
            return fallback
        }
        return key
    }

    private static func lookup(_ key: String, in code: String) -> String? {
        guard let path = Bundle.module.path(forResource: code, ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            return nil
        }
        let value = bundle.localizedString(forKey: key, value: nil, table: nil)
        return value == key ? nil : value
    }

    /// Loads all key/value pairs for a language. Used by tests and diagnostics.
    public static func table(for code: String) -> [String: String] {
        guard let path = Bundle.module.path(forResource: code, ofType: "lproj"),
              let bundle = Bundle(path: path),
              let stringsURL = bundle.url(forResource: "Localizable", withExtension: "strings"),
              let data = try? Data(contentsOf: stringsURL),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let dictionary = plist as? [String: String] else {
            return [:]
        }
        return dictionary
    }
}
