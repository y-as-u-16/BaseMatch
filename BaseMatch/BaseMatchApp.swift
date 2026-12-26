import SwiftData
import SwiftUI

@main
struct BaseMatchApp: App {
    private let container: ModelContainer
    @State private var adsGate = AdsGate(client: .live) {
        await AdsConfiguration.bannerUnitID(
            infoValue: Bundle.main.object(forInfoDictionaryKey: AdsConfiguration.bannerUnitIDKey),
            arguments: CommandLine.arguments,
            isRunningTests: ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil,
            isDebugBuild: Self.isDebugBuild,
            readDistribution: AppDistribution.current
        )
    }

    private static var isDebugBuild: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }

    init() {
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
        }
        .modelContainer(container)
    }
}
