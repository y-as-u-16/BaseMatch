import SwiftUI

enum AppTheme {
    static let fieldGreen = Color(hex: 0x1B4332)
    static let leatherBrown = Color(hex: 0x5C4033)
    static let stitchRed = Color(hex: 0xC62828)
    static let trophyGold = Color(hex: 0xD4A017)

    /// ダークでは fieldGreen が沈んで文字が読めないため、明度を上げた同系色を使う。
    /// 塗りの面には使わない（白文字が載らず、暗い画面から浮く）。面は `fieldGreenSurfaceDark`。
    static let fieldGreenDark = Color(hex: 0x5CB88A)
    /// ダークでヒーローやパネルを塗る深緑。白文字で 9:1 を確保しつつ、背景の黒緑と段差を作る。
    static let fieldGreenSurfaceDark = Color(hex: 0x1D4A36)
    static let leatherBrownDark = Color(hex: 0xC9A98C)
    static let stitchRedDark = Color(hex: 0xFF8A80)
    static let trophyGoldDark = Color(hex: 0xEFC15A)
    /// trophyGold はライトの白地で 2.4:1 しか取れないため、文字にはこの暗い金を使う。
    static let trophyGoldText = Color(hex: 0x8A6100)
}

/// 4pt グリッド。レイアウトの余白はこのトークンだけを使い、直値を書かない。
enum Spacing {
    /// 4pt — アイコンとラベルなど、密着した要素の間。
    static let xxs: CGFloat = 4
    /// 8pt — 行内の要素間。
    static let xs: CGFloat = 8
    /// 12pt — 小見出しと本文など、まとまりの内側。
    static let sm: CGFloat = 12
    /// 16pt — 画面の左右余白、カード内側の標準。
    static let md: CGFloat = 16
    /// 24pt — セクション間。
    static let lg: CGFloat = 24
    /// 32pt — 画面上の大きな区切り。
    static let xl: CGFloat = 32
}

/// 角丸。iOS のグループ化セル（10pt）を基準に、少数のトークンへ寄せる。
enum Radius {
    /// 8pt — バッジ・チップなど小さな面。
    static let small: CGFloat = 8
    /// 12pt — カード・パネルの標準。
    static let medium: CGFloat = 12
    /// 16pt — 画面幅いっぱいの大きな面。
    static let large: CGFloat = 16
}

enum Layout {
    /// HIG の最小タップ領域。
    static let minTapTarget: CGFloat = 44
}

/// 役割ベースの配色。文字はシステム色に委ね、ブランド色はアクセントと濃色面にだけ使う。
/// 「文字・アイコン用の primary」と「面を塗る primaryFill」を分けるのが要点で、
/// ダークで明るい緑を面に塗ると白文字が 2:1 まで落ちて読めなくなる。
struct AppColors {
    let colorScheme: ColorScheme

    private var isDark: Bool { colorScheme == .dark }

    // MARK: - ブランドアクセント

    /// 文字・アイコン・ボタンの塗りに使う緑。
    var primary: Color { isDark ? AppTheme.fieldGreenDark : AppTheme.fieldGreen }
    var onPrimary: Color { isDark ? Color(hex: 0x062514) : .white }

    /// ヒーローやサマリーパネルなど、広い面を塗る深緑。上には `onDark` 系の文字を載せる。
    var primaryFill: Color { isDark ? AppTheme.fieldGreenSurfaceDark : AppTheme.fieldGreen }

    var secondary: Color { isDark ? AppTheme.leatherBrownDark : AppTheme.leatherBrown }
    var tertiary: Color { isDark ? AppTheme.stitchRedDark : AppTheme.stitchRed }
    var error: Color { tertiary }

    /// 塗り・アイコン用の金。文字には `goldText` を使う。
    var gold: Color { isDark ? AppTheme.trophyGoldDark : AppTheme.trophyGold }
    var goldText: Color { isDark ? AppTheme.trophyGoldDark : AppTheme.trophyGoldText }
    /// gold は明度が高く、白文字ではコントラストが取れない。
    var onGold: Color { Color(hex: 0x3A2A05) }

    // MARK: - 勝敗

    var winColor: Color { primary }
    var drawColor: Color { goldText }
    /// 半透明のシステム色だと塗りに使ったとき下地が透けて濁るため、不透明のグレーにする。
    var lossColor: Color { isDark ? Color(hex: 0x9AA29E) : Color(hex: 0x6C6C70) }

    // MARK: - 背景

    /// ダークのシステム色は純黒背景 + #1C1C1E カードでコントラスト比 1.2:1 しかなく、
    /// 影も純黒背景では効かないためカードが消える。緑寄りの黒で段階を作り直す。
    var groupedBackground: Color { isDark ? Color(hex: 0x111412) : Color(.systemGroupedBackground) }
    var cardBackground: Color { isDark ? Color(hex: 0x1F2421) : Color(.secondarySystemGroupedBackground) }

    /// カード上のステッパーやチップ、背景上の副次ボタンの地。
    /// システムの tertiarySystemFill は青灰色で緑寄りの面に載ると濁るため、ダークは白の薄塗りにする。
    var fill: Color { isDark ? Color.white.opacity(0.08) : Color(.tertiarySystemFill) }

    /// ダークでは影が沈むため、薄い輪郭線で浮きを作る。強すぎると灰色の縁取りに見える。
    var cardBorder: Color { isDark ? Color.white.opacity(0.06) : .clear }
    var cardBorderWidth: CGFloat { isDark ? 1 : 0 }

    // MARK: - 文字

    var onSurface: Color { Color(.label) }
    var onSurfaceVariant: Color { Color(.secondaryLabel) }
    var onSurfaceTertiary: Color { Color(.tertiaryLabel) }

    // MARK: - 区切り

    var outlineVariant: Color { Color(.separator).opacity(0.6) }

    // MARK: - カレンダー

    /// 日本のカレンダー慣習に合わせ、日曜と土曜だけ文字色を変える。
    /// 週の並びは日曜始まりで、index は Calendar の weekday - 1。
    /// システムの赤・青はライトの白地で 4.5:1 に届かないため、暗めの値を使う。
    func weekdayColor(_ index: Int, default defaultColor: Color) -> Color {
        switch index {
        case 0: tertiary
        case 6: isDark ? Color(hex: 0x7FB2FF) : Color(hex: 0x0059C1)
        default: defaultColor
        }
    }

    // MARK: - 濃色面（primaryFill）の上

    var onDark: Color { .white }
    var onDarkVariant: Color { .white.opacity(0.8) }
    var onDarkSeparator: Color { .white.opacity(0.2) }
    var onDarkFill: Color { .white.opacity(0.15) }
}

private struct AppColorsKey: EnvironmentKey {
    static let defaultValue = AppColors(colorScheme: .light)
}

extension EnvironmentValues {
    var appColors: AppColors {
        get { self[AppColorsKey.self] }
        set { self[AppColorsKey.self] = newValue }
    }
}

extension View {
    /// 配色は colorScheme から導出するため、ルートで一度だけ注入する。
    func provideAppColors(_ colorScheme: ColorScheme) -> some View {
        environment(\.appColors, AppColors(colorScheme: colorScheme))
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}
