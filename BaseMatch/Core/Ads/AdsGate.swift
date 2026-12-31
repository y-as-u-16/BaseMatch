import Observation
import OSLog

/// 広告を読み込む前に、ヨーロッパなどの同意 → 追跡の確認の順で済ませる。済むまでは画面に枠 ID を渡さない。
@MainActor
@Observable
final class AdsGate {
    /// nil の間、画面は広告を出さない。
    var bannerUnitID: String? { allowsAds() ? preparedUnitID : nil }
    private var preparedUnitID: String?
    /// 同意を後から変えられるようにする義務がある地域だけ true。
    private(set) var showsPrivacyOptions = false

    @ObservationIgnored private let client: AdsConsentClient
    /// 広告オフに登録中か、まだ確かめ終わっていないときは false。その間は同意も追跡も聞かず、SDK も始めない。
    @ObservationIgnored private let allowsAds: @MainActor () -> Bool
    @ObservationIgnored private let resolveUnitID: @MainActor () async -> String?
    /// 同時に呼ばれても調べるのは一度だけにするため、結果でなく Task を持つ。
    @ObservationIgnored private lazy var configuredUnitID = Task { await resolveUnitID() }
    @ObservationIgnored private var isPreparing = false
    /// 設定で先に同意した人にも、最初の試合を記録してホームに戻るまでは追跡を聞かず、広告も始めない。
    @ObservationIgnored private var mayStartAds = false
    @ObservationIgnored private var hasStartedAds = false
    private static let logger = Logger(subsystem: "com.basematch.app", category: "Ads")

    /// - Parameter resolveUnitID: 広告を出さないときは nil を返す。
    init(
        client: AdsConsentClient,
        allowsAds: @escaping @MainActor () -> Bool,
        resolveUnitID: @escaping @MainActor () async -> String?
    ) {
        self.client = client
        self.allowsAds = allowsAds
        self.resolveUnitID = resolveUnitID
    }

    func mayPrompt() async -> Bool {
        await configuredUnitID.value != nil && !client.hasAnsweredTracking()
    }

    /// 入力中に確認を割り込ませないため、割り込めない場面では途中でやめる。割り込めるようになったら呼び直す。
    func prepare(canInterrupt: @MainActor () -> Bool) async {
        guard allowsAds(), let unitID = await configuredUnitID.value, allowsAds(), preparedUnitID == nil, !isPreparing
        else { return }
        isPreparing = true
        defer { isPreparing = false }
        do {
            try await client.updateConsentInfo()
            showsPrivacyOptions = client.requiresPrivacyOptions()
            let presentForm = try await client.loadRequiredConsentForm()
            guard canInterrupt(), allowsAds() else { return }
            try await presentForm?()
        } catch {
            // 圏外などで失敗しても、前回までの同意が残っていれば広告は出せる。出せないときは次の機会にやり直す。
            Self.logger.notice("Consent update failed: \(error.localizedDescription, privacy: .public)")
        }
        guard canInterrupt(), allowsAds() else { return }
        mayStartAds = true
        await requestTrackingIfConsented()
        applyConsent(unitID: unitID)
    }

    /// 試合を全部消した人には `prepare` が始まらない。それでも同意を変えられるよう、設定を開いたときに状態だけ確かめる。
    func refreshPrivacyOptions() async {
        guard allowsAds(), await configuredUnitID.value != nil, allowsAds(), preparedUnitID == nil, !isPreparing
        else { return }
        do {
            try await client.updateConsentInfo()
        } catch {
            Self.logger.notice("Consent refresh failed: \(error.localizedDescription, privacy: .public)")
        }
        showsPrivacyOptions = client.requiresPrivacyOptions()
    }

    func presentPrivacyOptions() async throws {
        let unitID = await configuredUnitID.value
        defer { applyConsent(unitID: unitID) }
        try await client.presentPrivacyOptions()
        await requestTrackingIfConsented()
    }

    private var needsTrackingAnswer: Bool {
        client.allowsTrackingRequest() && !client.hasAnsweredTracking()
    }

    private func requestTrackingIfConsented() async {
        guard allowsAds(), mayStartAds, client.canRequestAds(), needsTrackingAnswer else { return }
        await client.requestTracking()
    }

    private func applyConsent(unitID: String?) {
        showsPrivacyOptions = client.requiresPrivacyOptions()
        // アプリが前面に無いと、追跡の確認は出ないまま終わる。答えが無いうちは始めず、次の機会に聞き直す。
        guard let unitID, allowsAds(), mayStartAds, client.canRequestAds(), !needsTrackingAnswer else {
            preparedUnitID = nil
            return
        }
        if !hasStartedAds {
            hasStartedAds = true
            client.startAds()
        }
        preparedUnitID = unitID
    }
}
