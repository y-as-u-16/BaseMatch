import SwiftUI

/// 4pt グリッド。レイアウトの余白はこのトークンだけを使い、直値を書かない。
enum Spacing {
    /// 2pt — 数字とその見出しなど、1つの塊に見せたい要素の間。
    static let hairline: CGFloat = 2
    /// 4pt — アイコンとラベルなど、密着した要素の間。
    static let xxs: CGFloat = 4
    /// 8pt — 行内の要素間。
    static let xs: CGFloat = 8
    /// 12pt — 小見出しと本文など、まとまりの内側。
    static let sm: CGFloat = 12
    /// 16pt — 画面の左右余白、セクション間。
    static let md: CGFloat = 16
    /// 24pt — `List` を使わない画面の、まとまりの間。
    static let lg: CGFloat = 24
}

enum Radius {
    /// 14pt — 打席結果のボタン。
    static let button: CGFloat = 14
}

enum Layout {
    /// HIG の最小タップ領域。
    static let minTapTarget: CGFloat = 44
}

extension Color {
    /// 標準部品が白文字を載せる所（カレンダーの選択日、iOS 25 までの塗りボタン）用。ダークの明るい緑では白が読めない。
    /// `Color.accentColor` は tintColor を参照し、ここで使うと無限再帰で落ちるため、アセットの色を直接指す。
    static let accentBehindWhiteText = Color(UIColor {
        $0.userInterfaceStyle == .dark
            ? UIColor(red: 0.08, green: 0.53, blue: 0.25, alpha: 1)
            : UIColor(resource: .accent)
    })
}

/// 得点と成績の数字に使う、太く幅の狭い SF。
/// 固定 pt だと文字サイズの設定が効かないため、`relativeTo` の倍率で伸縮させる。
private struct ScoreFontModifier: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight

    init(size: CGFloat, weight: Font.Weight, relativeTo textStyle: Font.TextStyle) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: textStyle)
        self.weight = weight
    }

    func body(content: Content) -> some View {
        content
            .font(.system(size: size, weight: weight).width(.condensed).monospacedDigit())
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }
}

extension View {
    func scoreFont(
        _ size: CGFloat,
        weight: Font.Weight = .heavy,
        relativeTo textStyle: Font.TextStyle = .title2
    ) -> some View {
        modifier(ScoreFontModifier(size: size, weight: weight, relativeTo: textStyle))
    }

    /// 画面でいちばん押してほしいボタン。ガラスの見た目は iOS 26 からなので、それより前は標準の塗りにする。
    @ViewBuilder
    func primaryActionStyle() -> some View {
        if #available(iOS 26, *) {
            // `.accentColor` だと下のツールバーで標準の青になるため、アセットの色を直接指す。
            buttonStyle(.glassProminent).tint(Color(.accent))
                // ツールバーの外では文字が白のままで、ダークの明るい緑に埋もれる。
                .foregroundStyle(Color(.systemBackground))
        } else {
            buttonStyle(.borderedProminent).tint(.accentBehindWhiteText)
        }
    }
}
