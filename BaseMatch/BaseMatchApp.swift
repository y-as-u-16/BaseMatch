import SwiftData
import SwiftUI

@main
struct BaseMatchApp: App {
    private let container: ModelContainer
    @State private var adFreeStore: AdFreeStore
    @State private var adsGate: AdsGate

    init() {
        let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        let adFreeStore = AdFreeStore(client: isRunningTests ? .inactive : .live)
        _adFreeStore = State(initialValue: adFreeStore)
        _adsGate = State(initialValue: AdsGate(client: .live, allowsAds: { adFreeStore.allowsAds }) {
            await AdsConfiguration.bannerUnitID(
                infoValue: Bundle.main.object(forInfoDictionaryKey: AdsConfiguration.bannerUnitIDKey),
                arguments: CommandLine.arguments,
                isRunningTests: isRunningTests,
                isDebugBuild: AdsConfiguration.isDebugBuild,
                readDistribution: { await AppDistribution.current() }
            )
        })
        do {
            container = try ModelContainer(
                for: MyTeam.self, Player.self, Game.self, InningScore.self,
                PlateAppearance.self, PitchingAppearance.self
            )
        } catch {
            fatalError("SwiftData の初期化に失敗しました: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(adsGate)
                .environment(adFreeStore)
        }
        .modelContainer(container)
    }
}
