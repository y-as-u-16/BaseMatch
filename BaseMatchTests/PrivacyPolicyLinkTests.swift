import Foundation
import Testing

@testable import BaseMatch

@MainActor
@Suite("プライバシーポリシーのリンク先")
struct PrivacyPolicyLinkTests {
    private let japanesePage = "https://y-as-u-16.github.io/privacy/basematch/"
    private let englishPage = "https://y-as-u-16.github.io/privacy/basematch/en/"

    @Test("アプリ内で選んだ言語のページを開き、切り替えにも追従する")
    func followsSelectedLanguage() throws {
        let original = L10nLanguage.shared.overrideLocale
        defer { L10nLanguage.shared.overrideLocale = original }
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID().uuidString)"))
        let settings = AppSettings(defaults: defaults)

        settings.language = .japanese
        #expect(L10n.privacyPolicyURL.absoluteString == japanesePage)

        settings.language = .english
        #expect(L10n.privacyPolicyURL.absoluteString == englishPage)
    }

    @Test("端末に合わせるときは、画面の文言と同じ言語のページを開く")
    func matchesDisplayedLanguageWhenFollowingSystem() {
        let original = L10nLanguage.shared.overrideLocale
        defer { L10nLanguage.shared.overrideLocale = original }
        L10nLanguage.shared.overrideLocale = nil

        let isJapaneseShown = String(localized: L10n.settingsPrivacyPolicy) == "プライバシーポリシー"
        #expect(L10n.privacyPolicyURL.absoluteString == (isJapaneseShown ? japanesePage : englishPage))
    }
}
