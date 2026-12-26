//
//  BaseMatchTests.swift
//  BaseMatchTests
//

import Foundation
import Observation
import Testing
@testable import BaseMatch

struct BaseMatchTests {

    @Test func example() async throws {
        // Write your test here and use APIs like `#expect(...)` to check expected conditions.
        // Swift Testing Documentation
        // https://developer.apple.com/documentation/testing
    }

}

@Suite("L10n の言語切り替え")
@MainActor
struct L10nLocaleTests {
    @Test("locale を渡すと訳が切り替わる")
    func overrideLocaleSwitchesTranslation() {
        let original = L10nLanguage.shared.overrideLocale
        defer { L10nLanguage.shared.overrideLocale = original }

        L10nLanguage.shared.overrideLocale = Locale(identifier: "ja_JP")
        let ja = String(localized: L10n.settingsLanguage)

        L10nLanguage.shared.overrideLocale = Locale(identifier: "en_US")
        let en = String(localized: L10n.settingsLanguage)

        #expect(ja == "言語")
        #expect(en == "Language")
    }

    @Test("デフォルトのチーム名に添える印は、かっこも含めて選んだ言語の書き方になる")
    func defaultTeamNameFollowsLanguage() {
        let original = L10nLanguage.shared.overrideLocale
        defer { L10nLanguage.shared.overrideLocale = original }

        L10nLanguage.shared.overrideLocale = Locale(identifier: "ja_JP")
        #expect(String(localized: L10n.defaultMyTeamName("100%ズ")) == "100%ズ（デフォルト）")

        L10nLanguage.shared.overrideLocale = Locale(identifier: "en_US")
        #expect(String(localized: L10n.defaultMyTeamName("100%ズ")) == "100%ズ (Default)")
    }

    /// 通知が届かないと、表示済みの画面に前の言語が残る（#63）。
    @Test("文言を読んだ側に、言語の変更が通知される")
    func changingLocaleNotifiesReaders() async {
        let original = L10nLanguage.shared.overrideLocale
        defer { L10nLanguage.shared.overrideLocale = original }
        L10nLanguage.shared.overrideLocale = Locale(identifier: "ja_JP")

        await confirmation { notified in
            withObservationTracking {
                _ = String(localized: L10n.settingsLanguage)
            } onChange: {
                notified()
            }
            L10nLanguage.shared.overrideLocale = Locale(identifier: "en_US")
        }
    }
}

@Suite("AppSettings")
@MainActor
struct AppSettingsTests {
    @Test("言語を変えると L10n に反映される")
    func changingLanguageUpdatesL10n() {
        let original = L10nLanguage.shared.overrideLocale
        defer { L10nLanguage.shared.overrideLocale = original }
        let defaults = UserDefaults(suiteName: "test-\(UUID().uuidString)")!
        let settings = AppSettings(defaults: defaults)

        settings.language = .english
        #expect(String(localized: L10n.settingsLanguage) == "Language")

        settings.language = .japanese
        #expect(String(localized: L10n.settingsLanguage) == "言語")
    }
}

@Suite("文字列補間")
@MainActor
struct StringInterpolationTests {
    /// LocalizedStringResource をそのまま文字列補間するとデバッグ表記
    /// （key: "..." defaultValue: ...）が出てしまう。#23 の再発防止。
    @Test("補間しても訳文が出る")
    func interpolationYieldsTranslation() {
        let composed = "\(String(localized: L10n.defaultMyTeamBadge))"

        #expect(!composed.contains("LocalizationValue"))
        #expect(!composed.contains("key:"))
        #expect(composed == "デフォルト" || composed == "Default")
    }
}
