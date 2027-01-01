# BaseMatch デザイン仕様

目的: Apple の標準部品を土台に、得点と成績の数字だけを大きく見せる。シンプルでスポーティ。
装飾は足さない。英語圏でもリリースしているため、英語を先に考え、日本語でも崩れないことを確かめる。

環境: デプロイターゲット iOS 17 / Swift 6

---

## 1. 基本方針

- **部品は標準のものを使う。** `List` / `Form`（insetGrouped）・`Stepper`・`Picker`・`Menu`・
  `DisclosureGroup`・`UICalendarView`。新しい iOS の見た目（iOS 26 のガラスなど）に自動で追従できる
- **目立たせるのは数字だけ。** 太く幅の狭い SF（`.scoreFont`）で、スコアボードのように見せる
- **色は緑1色。** 勝ち・安打・1位・押せるものにだけ使う。負けた側と 0 点は `.secondary` に落とす

**使わないもの**: 影、グラデーション、ベタ塗りの見出しパネル、カードの入れ子、飾りのアイコン、
独自の配色、選択時の拡大などの動き。

---

## 2. Design Token

トークンは `Core/Theme/AppTheme.swift` に定義する。

### Spacing

`hairline` 2 / `xxs` 4 / `xs` 8 / `sm` 12 / `md` 16 / `lg` 24。`lg` は購入画面のように `List` を使わない画面のまとまりの間だけに使う。
行の内側やセクションの間隔は `List` / `Form` に任せ、足りないところだけに使う。

### Color

| 名前 | 用途 |
|---|---|
| `Color.accentColor` | 緑。ライト `#057538` / ダーク `#33D166`（アセットの AccentColor） |
| `Color.accentBehindWhiteText` | 標準部品が白文字を載せる所（カレンダーの選択日、iOS 25 までの塗りボタン）。ダークだけ沈めた緑 |
| `Color(.splashBackground)` | 起動画面とスプラッシュの地の色。ライト・ダークとも `#057538`（アセットの SplashBackground） |

それ以外は `.primary` / `.secondary` とシステムの背景色だけを使う。
**勝敗は色だけで伝えず、必ず文字（Win / W、勝ち / 勝）を出す。**

### Typography

- 文章は SwiftUI のセマンティックフォント
- 数字は `.scoreFont(_:weight:relativeTo:)`。pt を渡すが、文字サイズの設定に合わせて伸縮する。
  `.font(.system(size:))` を直接書かない（Dynamic Type が効かなくなる）

### 大きい文字への対応

- 横に並べる所は縦積みに切り替える。得点表・打席ボタン・試合の行は `isAccessibilitySize`、列の多い成績表と `MetricRow` は一段早い `.xxxLarge` から
- 得点表と成績表の列幅は固定。広げると全部の回や名前が入らないため、数字の側を縮める

---

## 3. 共通コンポーネント

複数画面で使うものだけを `Core/Components/` に置く。

| コンポーネント | 用途 |
|---|---|
| `MatchupView` | 日付・勝敗と両チームの得点。自チームは常に左 |
| `LineScoreView` | 回ごとの得点表。先攻が上段 |
| `GameRow` | 試合の行（ホームと記録タブ） |
| `MetricRow` / `MetricView` | 数字と見出しの組と、その横並び（特大の文字では縦積み） |
| `CountStepper` | 標準の `Stepper` に大きめの数字を添えた行 |
| `PlayerNameRow` | 選手名の入力と名簿からの選択 |
| `EmptyStateView` | 空の状態（`ContentUnavailableView`） |
| `AddGameButton` | 右上の「＋」 |
| `.primaryActionStyle()` | その画面でいちばん押してほしいボタン。1画面に1つ。iOS 26 では `Color(.accent)` で塗り（`.accentColor` は下のツールバーで青になる）、文字は `systemBackground`（ライトは白、ダークは黒） |

---

## 4. 画面ごとの決まり

- **操作の置き場所**: 主な操作は右上か下のツールバー。削除など頻度の低いものは「…」メニューとスワイプ
- **カレンダー**: `UICalendarView`。日付の下に勝敗の文字を出す（1日3試合分まで）
- **試合詳細**: 打者1人を1行にまとめ、開くと打席が並ぶ。打席を押すと編集
- **打席入力**: 続けて何打席も入れるのが主な使い方なので、「保存して次へ」を主ボタンにする
- **成績**: 打撃とピッチングを切り替える。上に各部門の1位、下に1人1行の表
- **広告**: ホーム・記録・成績・設定にバナーを1つずつ（`BannerAdSection`）。入力画面と試合詳細には置かない。
  届かないときは余白も残さない。場所と理由は [ADS.md](ADS.md)
- **広告オフの購入**: 入口は設定の「広告」の区画だけ。購入画面はシートで、上から、見出し・価格（`GroupBox`）・
  登録ボタン・復元・自動更新の説明・規約のリンク。中身は [PURCHASES.md](PURCHASES.md)

---

## 5. 状態設計

通常状態だけでなく Empty / Loading / Error / Disabled / First Use も設計対象とする。

- **Empty**: `ContentUnavailableView` に統一する。単に「データがありません」ではなく、
  次に取るべき行動を示す（`EmptyStateView` の CTA）
- **Loading**: `ProgressView`
- **Error**: `alert` か Form の footer にインライン表示する。**無言で握り潰さない**。
  画面は閉じず、入力も残す。作りは [ARCHITECTURE.md](ARCHITECTURE.md) の「保存の流れ」

---

## 6. Accessibility / Localization

- **Dynamic Type**: セマンティックフォントを使う。固定幅・固定高さは `minWidth` / `minHeight` にする
- **Touch Target**: 44pt 以上
- **VoiceOver**: 意味のまとまりに `.accessibilityElement(children: .combine)`、
  アイコンのみのボタンに `.accessibilityLabel`
- **色だけに依存しない**: 状態は文字やアイコンでも示す
- **Localization**: 日本語・英語の両方でレイアウトが成立すること。
  英語化による Text Expansion に耐えるよう固定幅を避ける

---

## 7. 実装ルール

- 文言は `L10n` に追加して使う。画面に直書きしない
- `Domain/` と `Models/` は SwiftUI / UIKit を import しない
- ビルドと既存ユニットテストが通ること
- コメントは「なぜ」だけを 1-2 行。コードを読めば分かることは書かない

## 8. 確認コマンド

```bash
xcodebuild -project BaseMatch.xcodeproj -scheme BaseMatch \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' build 2>&1 | grep -E "error:|BUILD"

xcodebuild test -project BaseMatch.xcodeproj -scheme BaseMatch \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -only-testing:BaseMatchTests 2>&1 | grep -E "error:|TEST SUCCEEDED|TEST FAILED"
```
