# BaseMatch の設計

理想形ではなく、今のコードの作りを書く。作りを変えたら、ここも直す。
画面の仕様は [DESIGN_SPEC.md](DESIGN_SPEC.md)、広告は [ADS.md](ADS.md)、成績計算の細かい決まりは [MIGRATION_SPEC.md](MIGRATION_SPEC.md) を見る。
`MIGRATION_SPEC.md` は移行したときの記録で、勝敗と得点の集計は今のコードと違う。得点の読み方は、下の「データのつなぎ方」が正しい。

## 全体の形

SwiftUI + SwiftData。ViewModel は置かず、1つの `AppStore` を全画面で共有する。

```
画面（Features） ──呼ぶ──▶ AppStore ──▶ Repository ──▶ SwiftData（端末内）
      ▲                      │
      └── 配列の変化で描き直す ─┘
```

## フォルダの役割

| フォルダ | 役割 |
|---|---|
| `BaseMatch/Models` | 保存するデータの形（SwiftData の `@Model`）。`Models.swift` の1ファイルに6つ |
| `BaseMatch/Domain` | 画面を持たない処理。`AppStore`、Repository、成績計算、入力の下書きと規則 |
| `BaseMatch/Core` | 複数の画面で使うもの。共通部品、テーマ、多言語、言語と外観の設定、広告、撮影用のデモデータ |
| `BaseMatch/Features` | 画面。`Home` / `Games` / `Stats` / `Settings` / `MyTeam` と、起動とタブを受け持つ `RootView.swift` |

アプリの入口は `BaseMatchApp.swift`。保存先（`ModelContainer`）と `AdsGate` を作り、`RootView` を開く。

`Domain` と `Core` は互いに使い合っている。`Core` の共通部品は `AppStore` やモデルを受け取り、`AppStore` は文言のために `Core` の `L10n` を使う。

## データの持ち方

`AppStore`（`Domain/AppStore.swift`）が、試合・打席・投球・チーム・選手・イニング得点の配列をメモリに持つ。
SwiftData の `@Query` は画面ごとの読み込みになるため使わない。どの画面でも同じ配列から集計や絞り込みができるよう、全件を持つ。端末内だけで件数が少ないことが前提になる。

- `RootView` が起動時に `AppStore` を1つ作って `load()` を呼び、`.environment(store)` で配る
- 画面は `@Environment(AppStore.self)` で受け取る。追加・変更・削除は `AppStore` のメソッドを通す。`private(set)` で防げるのは配列そのものの変更（差し替え・追加・削除）だけで、中のモデルの値を画面から直接書き換えることは、コンパイラでは止まらない
- 言語と外観は別の `AppSettings`（`UserDefaults` に保存）、広告を出せるかは `AdsGate` が持つ

## 保存の流れ

1. 画面が `AppStore` のメソッドを呼ぶ
2. `AppStore` が `GameRepository` / `MyTeamRepository` / `PlayerRepository` を呼ぶ。`Domain` にあるが、SwiftData の `ModelContext` を直接使う
3. Repository が入力を確かめ、`saveOrRollback`（`Domain/ModelContext+Write.swift`）の中で変更する
4. 成功したら、`AppStore` が関係する配列を読み直し、画面が描き直される

`saveOrRollback` は、変更をまとめて1回だけ保存し、途中か保存で失敗したらすべて操作前に戻す。使うときの決まりは2つ。

- **入れ子にしない。** 内側だけが先に保存され、外側の失敗で戻せなくなる
- **まとめて消すときは `deleteOnSave` を使う。** SwiftData の `delete(model:where:)` は保存を待たずに書き込み、戻せない

失敗すると、`AppStore` は `errorMessage` に理由を入れて全件を読み直し、戻り値のあるメソッドは `nil` を返す。
**`AppStore` が失敗した理由を画面に出すのは、選手の追加、チーム・選手の改名、打席の「保存して次へ」だけ。** ほかの操作は、失敗しても何も出ない。打席・投球のふつうの保存、イニング得点の保存、試合詳細での試合の削除では、失敗しても画面が閉じるか次へ進む。[DESIGN_SPEC.md](DESIGN_SPEC.md) の「握り潰さない」という方針には、まだ届いていない。

まとめて戻せるのは、Repository のメソッド1回分まで。試合の作成・編集画面は、試合とイニング得点を2回に分けて保存する。

例外は `Core/DemoDataSeeder.swift`。起動引数 `-seedDemoData` のときだけ動き、`AppStore` と Repository を通さない。**今の記録を消してから**書き込むので、自分の記録が入った端末では使わない。

## データのつなぎ方

SwiftData の `@Relationship` は使わず、値でつなぐ。

| つながり | 使う値 |
|---|---|
| 打席・投球・イニング得点 → 試合 | `gameId` |
| 試合・選手 → チーム | `myTeamId` |
| 打席・投球 → 選手 | **選手名**（`batterName` / `pitcherName`）。ID ではない |

自動でついてこないので、次は Repository が自分で行う。

- 試合を消すと、その打席・投球・イニング得点も消す。チームを消すと、その試合と選手も消す
- 選手を改名すると、同じチームの試合にある記録の名前も書き換える
- 選手を消しても、チームの成績が変わらないよう記録は残す

選手名でつなぐのは、保存済みの打席・投球の記録が名前しか持っておらず、ID に変えるとデータの移行が要るため。

`homeScore` は後攻、`awayScore` は先攻の得点で、自チームの得点とは限らない。自チームの得点は `Game.myTeamScore` で読む。

## 広告

`Core/Ads` にまとめる。広告の SDK を import してよいのはここだけ。
画面は `BannerAdSection` と `loadsBannerAd(_:)` で場所を置き、出すかどうかは `AdsConfiguration` と `AdsGate` が決める。同意を聞いて広告を準備するのはホーム、同意の状態の確認と変更は設定で行う。中身は [ADS.md](ADS.md)。

## 設計の検査

`scripts/check-architecture.sh` が、PR ごとに GitHub Actions の `guards` で動く。`guards` が失敗すると main にマージできない。手元では次で動かす。

```bash
./scripts/check-architecture.sh
```

| ルール | 理由 | 実際に止まるか |
|---|---|---|
| `Models` と `Domain` で SwiftUI・UIKit を import しない | 計算や保存を、画面なしでテストできるようにする | 止まる |
| 広告の SDK を `Core/Ads` の外で import しない | 出すかどうかの判断を画面に散らばらせない | 止まる |
| `Features` のフォルダどうしで画面を直接参照しない | 画面どうしが絡み合うのを防ぐ。共有するものは `Core` か `Domain` へ移す | **止まらない** |

### 検査の限界

- **`Features` どうしの検査は、違反を見つけられない。** あるフォルダの中を検索したあと、`grep -v "^${dir}"` でそのフォルダの行を除くため、見つけた行がすべて消える。`Home` に `StatsView` への参照を足しても通ることを確かめた
- そこを直しても、見るのは `<フォルダ名>View` という名前だけ。`GameRoute` や `CreateMyTeamSheet` のような名前は対象外
- 今のコードにも、フォルダをまたぐ参照がある
  - `Home` → `Settings`（`SettingsView`）、`Games`（`GameRoute` / `opensCreatedGame`）
  - `Games` → `MyTeam`（`CreateMyTeamSheet`）
  - `Settings` → `MyTeam`（`CreateMyTeamSheet` / `CreatePlayerSheet` / `RenameSheet`）
- `Models` と `Domain` は直下のファイルだけを見る。中にフォルダを作ると、その中は見ない
- `import struct SwiftUI.Color` のように型を指定した import は見つけない
- `Features` から SwiftData を直接使うことは、検査していない。今使っているのは、`AppStore` を作る `RootView` だけ
