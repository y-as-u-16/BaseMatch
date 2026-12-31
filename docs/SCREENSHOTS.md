# App Store 掲載画像の作り方

## 1. スクリーンショットを撮る

デモデータは `-seedDemoData` でアプリが自前で投入する。
表示言語に応じてチーム名・選手名も切り替わる（`DemoDataSeeder`）。広告と許可の確認は出ない。

```bash
# 日本語
xcodebuild test -project BaseMatch.xcodeproj -scheme BaseMatch \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' \
  -only-testing:BaseMatchUITests/ScreenshotTests \
  -testLanguage ja -testRegion JP -resultBundlePath /tmp/shots-ja.xcresult

# 英語
xcodebuild test ... -testLanguage en -testRegion US -resultBundlePath /tmp/shots-en.xcresult
```

xcresult から PNG を取り出す:

```bash
xcrun xcresulttool export attachments --path /tmp/shots-ja.xcresult --output-path /tmp/ex-ja
# manifest.json の suggestedHumanReadableName から目的のファイルを引く
```

撮れるのは次の5枚。`<srcDir>` に `01-home.png` のような名前で置く。

| ファイル | 画面 |
|---|---|
| `01-home` | ホーム |
| `02-record` | 記録（カレンダー） |
| `03-stats` | 成績（打撃） |
| `04-plate-input` | 打席入力 |
| `05-stats-pitching` | 成績（投球） |

数字の矛盾（打点と得点、アウト数など）は `DemoDataSeederTests` が見張る。
デモ試合は撮影日から45日前までに置く。撮るのは2月の後半以降で、月の17日以降がよい。
年の初めだと前の年の試合が今季の成績から外れ、月の前半だとカレンダーの勝敗の印が減る。

## 2. 見出しを合成する

```bash
swift tools/appstore/compose-screenshots.swift <srcDir> <outDir> <ja|en>
```

出力は 1320×2868（App Store 6.9インチ必須サイズ）・アルファなしの4枚。`<outDir>` は先に作っておく。

| ファイル | 使う画面 |
|---|---|
| `01-stats` | `03-stats` に `05-stats-pitching` を重ねる |
| `02-plate-input` | `04-plate-input` |
| `03-home` | `01-home` |
| `04-calendar` | `02-record` |

画面は、時計・下のメニュー・途中で切れる行が入らない位置で切り取っている。
アプリの画面や撮影する機種を変えたら、スクリプトの `Crop` の数字も見直し、できた画像を1枚ずつ開いて確かめる。

## 3. 画像をコミットする

合成した画像を `fastlane/screenshots/` の `ja/`（日本語）と `en-US/`（英語）へ写し、PR で `main` に入れる。
フォルダにある PNG が、名前の順にすべて登録される。
前の画像はファイル名が違うと残るので、置き換える前に消しておく。

1回で約4MB が履歴に残り続ける。試し撮りはコミットせず、登録する画像だけを入れる。

## 4. App Store Connect へ登録する

送り先は、App Store Connect で**編集できる版**（「提出準備中」など）。公開中の版の表示は変わらない。
編集できる版が無いときは、先に「バージョンを作る」で作る。

### GitHub から送る（ふだんはこちら）

スマホのブラウザからでもできる。鍵は GitHub Secrets のもの（TestFlight の配信と同じ）を使う。

1. リポジトリの **Actions** → 左の **Store Upload** → **Run workflow**
2. ブランチは `main` のまま、まず「調べるだけ」で動かし、緑になるのを見る（`main` 以外では何もせずに終わる）
3. もう一度「Run workflow」を押し、送るものを選ぶ
4. 緑になったら、App Store Connect で画像と説明文を確かめる

| 選ぶもの | 中身 | lane |
|---|---|---|
| 調べるだけ（既定） | 手元の画像、接続、編集できる版（審査待ちでないか）、言語、いまある画像。**何も変えない** | `check_store_listing` |
| バージョンを作る | 「バージョン番号」に入れた番号の、新しい版 | `create_store_version` |
| 画像だけ | `fastlane/screenshots/` | `upload_screenshots_only` |
| 文章だけ | `fastlane/metadata/` | `upload_text_only` |
| 両方 | 文章、画像の順 | `upload_metadata` |

「調べるだけ」が緑でも、鍵に書き換えの権限があるかまでは分からない。権限が無いときは、送り始めの最初の書き換えで断られて止まる。

審査への提出・価格の変更・ビルドの差し替えはしない。送ったあと、App Store Connect の画面で行う。

**説明文には広告オフのサブスクの案内が入っている。商品の登録（#66）が済むまで、「文章だけ」と「両方」は使わない。**

### 新しいバージョンを作る

アプリを公開したあと、次の画像や説明文を登録するには、次のバージョンが要る。

1. **Run workflow** で「バージョンを作る」を選び、「バージョン番号」に `2.4.0` のように入れる
2. 緑になったら、「調べるだけ」で送れる状態かを確かめる

- **番号は、アプリ側の `MARKETING_VERSION`（`BaseMatch.xcodeproj`）とそろえる。** 違う番号のビルドは、そのバージョンに選べない。アプリ側がまだ前の番号なら、TestFlight へ配信する前に上げる（Xcode の TARGETS → BaseMatch → General → Version で確かめられる）
- 公開方法は「審査に通ったら自動で公開」になる
- 次のときは、何も作らず理由を出して止まる: 番号が空・`2.4.0` の形でない・公開済みの版以下、公開前のバージョン（準備中・審査待ち・審査中・公開待ちなど）がすでにある
- 番号を間違えて作ったときは、App Store Connect の画面で直す

### 手元の Mac から送る

```bash
export APP_STORE_CONNECT_KEY_ID="..."
export APP_STORE_CONNECT_ISSUER_ID="..."
export APP_STORE_CONNECT_API_KEY="$(cat /path/to/AuthKey_XXXX.p8)"
export FASTLANE_TEAM_ID="..."

bundle exec fastlane check_store_listing       # 調べるだけ
STORE_VERSION=2.4.0 bundle exec fastlane create_store_version   # バージョンを作る
bundle exec fastlane upload_screenshots_only   # 画像だけ
bundle exec fastlane upload_text_only          # 文章だけ
bundle exec fastlane upload_metadata           # 両方
```

画像の枚数・大きさ・透過だけを確かめるときは、鍵が無くても動く。

```bash
bundle exec ruby tools/appstore/sync_screenshots.rb --check-local
```

### 失敗したとき

- **やり直しは「Re-run jobs」ではなく「Run workflow」から。** Re-run は、その実行をしたときの古い画像と文章を送る
- **「何も送らずに止めました」**: 画像が無い・大きさが違うなど。ストア側は変わっていない。画像を直して `main` に入れ、もう一度実行する
- **「編集できるバージョンがありません」**: 審査中なら終わるのを待つ。公開済みの版しか無ければ「バージョンを作る」を使う
- **「作成に失敗しました」**: 続けて出る理由（英語）を見る。権限や番号で断られたときは、そこを直してからやり直す。通信が切れたときは作れている場合があるので、先に「調べるだけ」で確かめる
- **「審査待ちのため変えられません」**: 画像は消えていない。審査から取り下げるか、終わるのを待つ
- **画像の途中で止まった**: 編集中の版の画像が減っていることがある。同じものをもう一度実行すれば、消してから全部入れ直す

### 仕組みで気をつけること

- **画像の送信に fastlane の `deliver` は使わない。** `overwrite_screenshots` は削除直後に
  アップロードを始めるため、ASC 側の反映が間に合わず「アップロードされていない」と
  誤判定してリトライし、毎回二重に登録される。`sync_screenshots` オプションも beta
  実装で、既存分があると `Retried uploading screenshots 0` のまま失敗する。
  `tools/appstore/sync_screenshots.rb` は、手元の確認 → 削除 → 0枚になるまで待機 →
  アップロード → 手元との照合を順に行うため、この問題が起きない
- **審査担当者向けの連絡先は、GitHub から送っても消えない。** `fastlane/metadata/review_information/` が
  無いと、`deliver` は連絡先の更新ごと飛ばす（fastlane 2.238.0 のソースで確認）
- **審査用の添付ファイルは、文章を送ると消える。** `deliver` は指定が無いと、登録済みの添付を削除する。
  添付を使うときは、文章を送ったあとに ASC の画面で付ける

## 素材の置き場所

| 対象 | 場所 | git |
|---|---|---|
| 掲載テキスト | `fastlane/metadata/` | 追跡する |
| スクリーンショット | `fastlane/screenshots/` | 追跡する（1回の差し替えで約4MB） |
| 審査担当者向け連絡先 | `fastlane/metadata/review_information/` | 除外（個人情報） |

## ASC の画面でしか設定できないもの

fastlane では入らないため、初回は手で設定する。

- プライマリカテゴリ（スポーツ）
- コンテンツ配信権
- アプリのプライバシー（広告のために Google が集めるデータ。一覧は [ADS.md](ADS.md)。広告入りの 2.3.0 を審査に出す前に更新する）
- 価格（無料）と配信国
- 年齢制限の質問票（すべて「なし」→ 4+）
- DSA トレーダーステータス（個人開発なら非トレーダー）
- ビルドの選択

※ 古いビルドが紐づいていると iPad のスクショを要求される。
  iPhone 専用化（`TARGETED_DEVICE_FAMILY = "1"`）以降のビルドを選ぶこと。
