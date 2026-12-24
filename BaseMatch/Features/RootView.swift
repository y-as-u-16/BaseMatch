import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(\.modelContext) private var modelContext

    @State private var store: AppStore?
    @State private var settings = AppSettings()
    @State private var isInitialized = false

    var body: some View {
        ZStack {
            if let store, isInitialized {
                MainTabView()
                    .environment(store)
                    .transition(.opacity)
            } else {
                SplashView()
                    .transition(.opacity)
            }
        }
        .environment(settings)
        .environment(\.locale, settings.language.locale ?? .autoupdatingCurrent)
        .preferredColorScheme(settings.theme.colorScheme)
        .task {
            if store == nil {
                if DemoDataSeeder.isRequested {
                    try? DemoDataSeeder.seed(context: modelContext)
                }
                let store = AppStore(context: modelContext)
                store.load()
                self.store = store
            }
            // 移行元と同じくスプラッシュを 1.5 秒見せる。
            try? await Task.sleep(for: .milliseconds(1500))
            withAnimation(.smooth(duration: 0.45)) { isInitialized = true }
        }
    }
}

struct SplashView: View {

    @State private var isVisible = false

    var body: some View {
        ZStack {
            Color.splashBackground
                .ignoresSafeArea()

            Image("SplashLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 200, height: 200)
                .opacity(isVisible ? 1 : 0)
        }
        .onAppear {
            withAnimation(.smooth(duration: 0.6)) { isVisible = true }
        }
    }
}

enum AppTab: Hashable {
    case home, record, stats
}

struct MainTabView: View {
    @State private var selection: AppTab = .home

    var body: some View {
        tabs
            // 外観ごとに色を持つ AccentColor アセットに任せる。固定の Color を渡すと、
            // UIKit 由来のメニューや Picker が外観の切り替えに追随しない。
            .tint(.accentColor)
            .sensoryFeedback(.selection, trigger: selection)
    }

    @ViewBuilder
    private var tabs: some View {
        if #available(iOS 18, *) {
            TabView(selection: $selection) {
                Tab(String(localized: L10n.navHome), systemImage: "house.fill", value: AppTab.home) {
                    HomeView()
                }
                Tab(String(localized: L10n.navRecord), systemImage: "calendar", value: AppTab.record) {
                    GamesView()
                }
                Tab(String(localized: L10n.navStats), systemImage: "chart.bar.fill", value: AppTab.stats) {
                    StatsView(selection: $selection)
                }
            }
        } else {
            TabView(selection: $selection) {
                HomeView()
                    .tabItem { Label(L10n.navHome, systemImage: "house.fill") }
                    .tag(AppTab.home)
                GamesView()
                    .tabItem { Label(L10n.navRecord, systemImage: "calendar") }
                    .tag(AppTab.record)
                StatsView(selection: $selection)
                    .tabItem { Label(L10n.navStats, systemImage: "chart.bar.fill") }
                    .tag(AppTab.stats)
            }
        }
    }
}
