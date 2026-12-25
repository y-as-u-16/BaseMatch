import GoogleMobileAds
import SwiftUI

/// `List` の途中に置く広告の区切り。届かないときは余白も含めて場所を取らない。
/// 同じ画面の `List` に `loadsBannerAd(_:)` を付けて使う。
struct BannerAdSection: View {
    let loader: BannerAdLoader

    var body: some View {
        if let banner = loader.banner, loader.openHeight > 0 {
            Section {
            } header: {
                // 行に置くと List が角を丸く切り抜いて広告が欠けるため、見出しに置く。
                BannerAdRepresentable(banner: banner)
                    .frame(width: banner.adSize.size.width, height: loader.openHeight)
                    .frame(maxWidth: .infinity)
                    // 前後の行と押し間違えないよう、区切りの間隔に足して離す。
                    .padding(.vertical, Spacing.xs)
                    .listRowInsets(EdgeInsets())
                    .accessibilityHidden(!loader.hasAd)
            }
        }
    }
}

private struct BannerAdRepresentable: UIViewRepresentable {
    let banner: BannerView

    func makeUIView(context: Context) -> UIView { UIView() }

    func updateUIView(_ container: UIView, context: Context) {
        guard banner.superview !== container else { return }
        container.subviews.forEach { $0.removeFromSuperview() }
        container.addSubview(banner)
    }
}

extension View {
    func loadsBannerAd(_ loader: BannerAdLoader) -> some View {
        modifier(BannerAdLoading(loader: loader))
    }
}

private struct BannerAdLoading: ViewModifier {
    /// `List` が左右に空ける余白。機種で 16 か 20 のため、広い方に合わせて行からはみ出さないようにする。
    private static let listMargin: CGFloat = 20

    @Environment(AdsGate.self) private var adsGate
    @State private var listWidth: CGFloat = 0
    let loader: BannerAdLoader

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { listWidth = $0 }
            .onChange(of: source, initial: true) { _, source in loader.update(source: source) }
            .onAppear { loader.reappear() }
    }

    private var source: BannerAdLoader.Source? {
        let width = listWidth - Self.listMargin * 2
        guard let unitID = adsGate.bannerUnitID, width > 0 else { return nil }
        return .init(unitID: unitID, width: width)
    }
}
