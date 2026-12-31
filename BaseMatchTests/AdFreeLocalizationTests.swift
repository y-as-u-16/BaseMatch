import Foundation
import Testing

@testable import BaseMatch

@MainActor
@Suite("広告オフの文言")
struct AdFreeLocalizationTests {
    @Test("価格と商品名を、日本語と英語の文に入れて出す", arguments: ["ja", "en"])
    func insertsPriceAndName(language: String) {
        let original = L10nLanguage.shared.overrideLocale
        defer { L10nLanguage.shared.overrideLocale = original }
        L10nLanguage.shared.overrideLocale = Locale(identifier: language)

        let isJapanese = language == "ja"
        #expect(String(localized: L10n.adFreePrice("¥250")) == (isJapanese ? "¥250 / 月" : "¥250 / month"))
        #expect(
            String(localized: L10n.adFreeSubscribe("¥250"))
                == (isJapanese ? "月額 ¥250 で登録" : "Subscribe for ¥250 / month")
        )
        let terms = String(localized: L10n.adFreeTerms("NAME"))
        #expect(terms.hasPrefix(isJapanese ? "「NAME」は" : "NAME is"))
        #expect(terms.contains(isJapanese ? "24時間前" : "24 hours"))
    }

    @Test("画面の文言は、どちらの言語でも訳が入っている", arguments: ["ja", "en"])
    func translatesScreens(language: String) {
        let original = L10nLanguage.shared.overrideLocale
        defer { L10nLanguage.shared.overrideLocale = original }
        L10nLanguage.shared.overrideLocale = Locale(identifier: language)

        let texts = [
            L10n.settingsAdsSection, L10n.adFreeRemoveAds, L10n.adFreeSubscribed, L10n.adFreeManageHint,
            L10n.adFreeRestore, L10n.adFreeHeadline, L10n.adFreeDescription, L10n.adFreeCancelAnytime,
            L10n.adFreeUnavailable, L10n.adFreeTermsOfUse, L10n.closeButton, L10n.retryButton,
            L10n.opensInBrowserHint,
        ]
        for text in texts.map({ String(localized: $0) }) {
            #expect(!["adFree.", "common.", "settings."].contains { text.hasPrefix($0) })
            #expect(text.allSatisfy(\.isASCII) == (language == "en"))
        }
    }

    @Test("知らせの文言は、どちらの言語でも訳が入っている", arguments: ["ja", "en"])
    func translatesNotices(language: String) {
        let original = L10nLanguage.shared.overrideLocale
        defer { L10nLanguage.shared.overrideLocale = original }
        L10nLanguage.shared.overrideLocale = Locale(identifier: language)

        let notices = [
            AdFreePurchaseOutcome.pending.notice, AdFreePurchaseOutcome.notAllowed.notice,
            AdFreePurchaseOutcome.failed.notice, AdFreeRestoreOutcome.restored.notice,
            AdFreeRestoreOutcome.nothingToRestore.notice, AdFreeRestoreOutcome.failed.notice,
        ].compactMap(\.self)
        #expect(notices.count == 6)
        for text in notices.flatMap({ [String(localized: $0.title), String(localized: $0.message)] }) {
            #expect(!text.hasPrefix("adFree."))
            #expect(text.allSatisfy(\.isASCII) == (language == "en"))
        }
    }
}
