import Observation
import OSLog

/// 広告を読み込む前に、ヨーロッパなどの同意 → 追跡の確認の順で済ませる。済むまでは枠 ID を渡さない。
@MainActor
@Observable
final class AdsGate {
    /// nil の間、画面は広告を出さない。
    private(set) var bannerUnitID: String?
    /// 同意を後から変えられるようにする義務がある地域だけ true。
    private(set) var showsPrivacyOptions = false

    @ObservationIgnored private let configuredUnitID: String?
    @ObservationIgnored private let client: AdsConsentClient
    @ObservationIgnored private var isPreparing = false
    @ObservationIgnored private var hasStartedAds = false
    private static let logger = Logger(subsystem: "com.basematch.app", category: "Ads")

    init(unitID: String?, client: AdsConsentClient) {
        configuredUnitID = unitID
        self.client = client
    }

    var mayPrompt: Bool { configuredUnitID != nil && !client.hasAnsweredTracking() }

    /// 入力中に確認を割り込ませないため、割り込めない場面では途中でやめる。割り込めるようになったら呼び直す。
    func prepare(canInterrupt: @MainActor () -> Bool) async {
        guard configuredUnitID != nil, bannerUnitID == nil, !isPreparing else { return }
        isPreparing = true
        defer { isPreparing = false }
        do {
            try await client.updateConsentInfo()
            let presentForm = try await client.loadRequiredConsentForm()
            guard canInterrupt() else { return }
            try await presentForm?()
        } catch {
            // 圏外などで失敗しても、前回までの同意が残っていれば広告は出せる。出せないときは次の機会にやり直す。
            Self.logger.notice("Consent update failed: \(error.localizedDescription, privacy: .public)")
        }
        guard canInterrupt() else { return }
        await requestTrackingIfConsented()
        applyConsent()
    }

    func presentPrivacyOptions() async throws {
        defer { applyConsent() }
        try await client.presentPrivacyOptions()
        await requestTrackingIfConsented()
    }

    private var needsTrackingAnswer: Bool {
        client.allowsTrackingRequest() && !client.hasAnsweredTracking()
    }

    private func requestTrackingIfConsented() async {
        guard client.canRequestAds(), needsTrackingAnswer else { return }
        await client.requestTracking()
    }

    private func applyConsent() {
        showsPrivacyOptions = client.requiresPrivacyOptions()
        // アプリが前面に無いと、追跡の確認は出ないまま終わる。答えが無いうちは始めず、次の機会に聞き直す。
        guard client.canRequestAds(), !needsTrackingAnswer else {
            bannerUnitID = nil
            return
        }
        if !hasStartedAds {
            hasStartedAds = true
            client.startAds()
        }
        bannerUnitID = configuredUnitID
    }
}
