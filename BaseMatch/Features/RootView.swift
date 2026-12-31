import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AdFreeStore.self) private var adFreeStore

    @State private var store: AppStore?
    @State private var settings = AppSettings()
    @State private var isInitialized = false
    @State private var alertMessage: LocalizedStringResource?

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
        .messageAlert($alertMessage)
        .task {
            Task { await adFreeStore.refresh() }
            await adFreeStore.observeUpdates()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            // 期限切れは、問い合わせるまで StoreKit から知らせが来ない。
            Task { await adFreeStore.refresh() }
        }
        .task {
            if store == nil {
                if DemoDataSeeder.isRequested {
                    try? DemoDataSeeder.seed(context: modelContext)
                }
                let store = AppStore(context: modelContext)
                alertMessage = failureMessage { try store.load() }
                self.store = store
            }
            // アプリ名を読める長さだけ見せる。
            try? await Task.sleep(for: .milliseconds(1000))
            withAnimation(.smooth(duration: 0.45)) { isInitialized = true }
        }
    }
}

struct SplashView: View {
    @State private var isNameVisible = false

    var body: some View {
        // 起動画面（Config/Info.plist）と同じ色・同じ位置にマークを置き、切り替わりを見せない。
        ZStack {
            Color(.splashBackground)

            Image(.splashMark)
                .accessibilityHidden(true)
                .overlay(alignment: .bottom) {
                    Text(L10n.appTitle)
                        .font(.system(size: 40, weight: .heavy).width(.condensed))
                        .foregroundStyle(.white)
                        .fixedSize()
                        .offset(y: 72)
                        .opacity(isNameVisible ? 1 : 0)
                }
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.smooth(duration: 0.4)) { isNameVisible = true }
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
                    HomeView(selection: $selection)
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
                HomeView(selection: $selection)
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
