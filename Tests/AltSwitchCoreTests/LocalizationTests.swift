import Foundation
import Testing
@testable import AltSwitchCore

@Suite("Localization")
struct LocalizationTests {
    @Test func englishAndChineseTablesHaveIdenticalCompleteKeys() {
        let english = L10n.table(for: "en")
        let chinese = L10n.table(for: "zh-Hans")
        #expect(!english.isEmpty)
        #expect(!chinese.isEmpty)
        #expect(Set(english.keys) == Set(chinese.keys))
        for (key, value) in english {
            #expect(!value.isEmpty, "Empty English value for \(key)")
            #expect(value != key, "Untranslated English value for \(key)")
        }
        for (key, value) in chinese {
            #expect(!value.isEmpty, "Empty Chinese value for \(key)")
            #expect(value != key, "Untranslated Chinese value for \(key)")
        }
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
        #expect(AppLanguage.allCases.count == 3)
        #expect(AppLanguage(rawValue: "zh-Hans") == .simplifiedChinese)
        #expect(AppLanguage(rawValue: "en") == .english)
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
