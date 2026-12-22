import Foundation

public enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case system
    case simplifiedChinese = "zh-Hans"
    case english = "en"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system:
            return L10n.t("language.system")
        case .simplifiedChinese:
            return "简体中文"
        case .english:
            return "English"
        }
    }
}

/// Central localization helper. All UI strings live in the AltSwitchCore resource bundle
/// (`en.lproj` / `zh-Hans.lproj`) so the app, CLI probe, and tests share one source of truth.
public enum L10n {
    /// Set at launch and whenever the user changes the language setting.
    public static var language: AppLanguage = .system

    public static func resolvedLanguageCode() -> String {
        switch language {
        case .simplifiedChinese:
            return "zh-Hans"
        case .english:
            return "en"
        case .system:
            let preferred = Locale.preferredLanguages.first ?? "en"
            return preferred.lowercased().hasPrefix("zh") ? "zh-Hans" : "en"
        }
    }

    /// Looks up a localized format string and applies optional format arguments.
    public static func t(_ key: String, _ args: CVarArg...) -> String {
        let code = resolvedLanguageCode()
        let format = string(forKey: key, languageCode: code)
        guard !args.isEmpty else { return format }
        return String(format: format, locale: Locale(identifier: code == "zh-Hans" ? "zh_Hans" : "en"), arguments: args)
    }

    /// Explicit-language lookup that does not depend on the global language setting (useful for tests/tools).
    public static func localized(_ key: String, language code: String, _ args: CVarArg...) -> String {
        let format = string(forKey: key, languageCode: code)
        guard !args.isEmpty else { return format }
        return String(format: format, locale: Locale(identifier: code == "zh-Hans" ? "zh_Hans" : "en"), arguments: args)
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
