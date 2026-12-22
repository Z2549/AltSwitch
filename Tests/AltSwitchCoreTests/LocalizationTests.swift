import Foundation
import Testing
@testable import AltSwitchCore

@Suite("Localization")
struct LocalizationTests {
    @Test func allLanguageTablesHaveIdenticalKeysAndPlaceholders() {
        let base = L10n.table(for: "en")
        #expect(!base.isEmpty)
        #expect(AppLanguage.supportedCodes.count == 8)
        #expect(Set(AppLanguage.supportedCodes) == Set(AppLanguage.allCases.compactMap(\.languageCode)))
        for code in AppLanguage.supportedCodes {
            let table = L10n.table(for: code)
            #expect(Set(table.keys) == Set(base.keys), "Key mismatch in \(code): missing \(Set(base.keys).subtracting(table.keys)), extra \(Set(table.keys).subtracting(base.keys))")
            for (key, baseValue) in base {
                let value = table[key] ?? ""
                #expect(!value.isEmpty, "Empty value in \(code) for \(key)")
                #expect(value != key, "Raw key leaked in \(code) for \(key)")
                let basePlaceholders = baseValue.components(separatedBy: "%@").count - 1
                let valuePlaceholders = value.components(separatedBy: "%@").count - 1
                #expect(valuePlaceholders == basePlaceholders, "Format placeholder mismatch in \(code) for \(key)")
            }
        }
    }

    @Test func additionalLanguageSamplesAndPreferredLanguageMapping() {
        #expect(L10n.localized("tab.general", language: "zh-Hant") == "一般")
        #expect(L10n.localized("tab.general", language: "ja") == "一般")
        #expect(L10n.localized("tab.general", language: "ko") == "일반")
        #expect(L10n.localized("tab.general", language: "de") == "Allgemein")
        #expect(L10n.localized("tab.general", language: "fr") == "Général")
        #expect(L10n.localized("tab.general", language: "es") == "General")

        #expect(L10n.resolvedLanguageCode(forPreferred: "zh-Hans-CN") == "zh-Hans")
        #expect(L10n.resolvedLanguageCode(forPreferred: "zh-CN") == "zh-Hans")
        #expect(L10n.resolvedLanguageCode(forPreferred: "zh-Hant-TW") == "zh-Hant")
        #expect(L10n.resolvedLanguageCode(forPreferred: "zh-TW") == "zh-Hant")
        #expect(L10n.resolvedLanguageCode(forPreferred: "zh-HK") == "zh-Hant")
        #expect(L10n.resolvedLanguageCode(forPreferred: "zh-Hant") == "zh-Hant")
        #expect(L10n.resolvedLanguageCode(forPreferred: "ja-JP") == "ja")
        #expect(L10n.resolvedLanguageCode(forPreferred: "ko-KR") == "ko")
        #expect(L10n.resolvedLanguageCode(forPreferred: "de-AT") == "de")
        #expect(L10n.resolvedLanguageCode(forPreferred: "fr-CA") == "fr")
        #expect(L10n.resolvedLanguageCode(forPreferred: "es-MX") == "es")
        #expect(L10n.resolvedLanguageCode(forPreferred: "en-US") == "en")
        #expect(L10n.resolvedLanguageCode(forPreferred: "ru-RU") == "en")
        #expect(L10n.resolvedLanguageCode(forPreferred: "pt-BR") == "en")
    }

    @Test func newLanguageFormattingMatchesPlaceholders() {
        #expect(L10n.localized("gesture.display.swipe", language: "ja", "3") == "3本指の左右スワイプ")
        #expect(L10n.localized("menu.switchWindowWithHotkey", language: "de", "⌥Tab") == "Fenster wechseln (⌥Tab)")
        #expect(L10n.localized("menu.switchWindowWithHotkey", language: "fr", "⌥Tab") == "Changer de fenêtre (⌥Tab)")
        #expect(L10n.localized("menu.switchWindowWithHotkey", language: "es", "⌥Tab") == "Cambiar de ventana (⌥Tab)")
    }

    @Test func explicitLanguageLookupAndFormatting() {
        #expect(L10n.localized("tab.general", language: "en") == "General")
        #expect(L10n.localized("tab.general", language: "zh-Hans") == "通用")
        #expect(L10n.localized("gesture.display.swipe", language: "en", "3") == "3-finger Swipe Left/Right")
        #expect(L10n.localized("gesture.display.swipe", language: "zh-Hans", "3") == "3 指左右滑动")
        #expect(L10n.localized("gesture.display.directional", language: "en", "3", L10n.localized("direction.down", language: "en")) == "3-finger Swipe Down")
        #expect(L10n.localized("gesture.display.directional", language: "zh-Hans", "3", L10n.localized("direction.down", language: "zh-Hans")) == "3 指下滑")
        #expect(L10n.localized("settings.gesture.triggerDistance", language: "en", "12%") == "Trigger distance 12%")
        #expect(L10n.localized("settings.gesture.triggerDistance", language: "zh-Hans", "12%") == "触发距离 12%")
        #expect(L10n.localized("menu.switchWindowWithHotkey", language: "en", "⌥Tab") == "Switch Windows (⌥Tab)")
        #expect(L10n.localized("menu.switchWindowWithHotkey", language: "zh-Hans", "⌥Tab") == "切换窗口（⌥Tab）")
    }

    @Test func pluralKeysAndLanguageNames() {
        #expect(L10n.localized("settings.appearance.rows.value.one", language: "en", "1") == "1 row")
        #expect(L10n.localized("settings.appearance.rows.value.other", language: "en", "3") == "3 rows")
        #expect(L10n.localized("settings.appearance.rows.value.one", language: "zh-Hans", "1") == "1 行")
        #expect(L10n.localized("settings.appearance.rows.value.other", language: "zh-Hans", "3") == "3 行")
        #expect(AppLanguage.simplifiedChinese.displayName == "简体中文")
        #expect(AppLanguage.english.displayName == "English")
        #expect(AppLanguage.traditionalChinese.displayName == "繁體中文")
        #expect(AppLanguage.japanese.displayName == "日本語")
        #expect(AppLanguage.korean.displayName == "한국어")
        #expect(AppLanguage.german.displayName == "Deutsch")
        #expect(AppLanguage.french.displayName == "Français")
        #expect(AppLanguage.spanish.displayName == "Español")
        #expect(AppLanguage.allCases.count == 9)
        #expect(AppLanguage(rawValue: "zh-Hans") == .simplifiedChinese)
        #expect(AppLanguage(rawValue: "en") == .english)
        #expect(AppLanguage(rawValue: "zh-Hant") == .traditionalChinese)
        #expect(AppLanguage(rawValue: "ja") == .japanese)
        #expect(AppLanguage(rawValue: "ko") == .korean)
        #expect(AppLanguage(rawValue: "de") == .german)
        #expect(AppLanguage(rawValue: "fr") == .french)
        #expect(AppLanguage(rawValue: "es") == .spanish)
        #expect(AppLanguage.system.languageCode == nil)
        #expect(AppLanguage.japanese.languageCode == "ja")
    }

    @Test func systemLanguageResolutionFallsBackToEnglishOrChinese() {
        let original = L10n.language
        defer { L10n.language = original }

        L10n.language = .english
        #expect(L10n.resolvedLanguageCode() == "en")
        #expect(L10n.t("common.cancel") == "Cancel")
        #expect(L10n.count(1, key: "settings.gestures.count") == "1 item")
        #expect(L10n.count(2, key: "settings.gestures.count") == "2 items")

        L10n.language = .simplifiedChinese
        #expect(L10n.resolvedLanguageCode() == "zh-Hans")
        #expect(L10n.t("common.cancel") == "取消")
        #expect(L10n.count(1, key: "settings.gestures.count") == "1 项")
        #expect(L10n.count(2, key: "settings.gestures.count") == "2 项")
    }

    @Test func missingKeyFallsBackToEnglishThenKey() {
        #expect(L10n.string(forKey: "definitely.missing.key", languageCode: "zh-Hans") == "definitely.missing.key")
    }
}
