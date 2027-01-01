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
| 調べるだけ（既定） | 版の状態と付いているビルド、終わっていない提出、サブスクの状態、手元の画像、言語、いまある画像。**何も変えない** | `check_store_listing` |
| バージョンを作る | 「バージョン番号」に入れた番号の、新しい版 | `create_store_version` |
| 画像だけ | `fastlane/screenshots/` | `upload_screenshots_only` |
| 文章だけ | `fastlane/metadata/` | `upload_text_only` |
| 両方 | 文章、画像の順 | `upload_metadata` |
| ビルドを付ける | 「バージョン番号」の版に「ビルド番号」のビルドを付ける | `attach_store_build` |
| 審査に提出 | 「バージョン番号」の版を審査に出す | `submit_store_version` |

「調べるだけ」が緑でも、鍵に書き換えの権限があるかまでは分からない。権限が無いときは、送り始めの最初の書き換えで断られて止まる。

審査に出るのは「審査に提出」を選んだときだけ。価格の変更はどれを選んでもしない。

**説明文には広告オフのサブスクの案内が入っている。商品の登録（#66）が済むまで、「文章だけ」と「両方」は使わない。**

### 新しいバージョンを作る

アプリを公開したあと、次の画像や説明文を登録するには、次のバージョンが要る。

1. **Run workflow** で「バージョンを作る」を選び、「バージョン番号」に `2.4.0` のように入れる
2. 緑になったら、「調べるだけ」で送れる状態かを確かめる

- **番号は、アプリ側の `MARKETING_VERSION`（`BaseMatch.xcodeproj`）とそろえる。** 違う番号のビルドは、そのバージョンに選べない。アプリ側がまだ前の番号なら、TestFlight へ配信する前に上げる（Xcode の TARGETS → BaseMatch → General → Version で確かめられる）
- 公開方法は「審査に通ったら自動で公開」になる
- 次のときは、何も作らず理由を出して止まる: 番号が空・`2.4.0` の形でない・公開済みの版以下、公開前のバージョン（準備中・審査待ち・審査中・公開待ちなど）がすでにある
- 番号を間違えて作ったときは、App Store Connect の画面で直す

### ビルドを付ける

1. TestFlight に上げたビルドの番号を、App Store Connect の TestFlight の画面か、TestFlight アプリで見る
2. **Run workflow** で「ビルドを付ける」を選び、「バージョン番号」に `2.4.0`、「ビルド番号」に `45` のように入れる

別のビルドが付いているときは差し替わる。審査には出ない。
次のときは、何も変えず理由を出して止まる: 番号の形がおかしい・公開前の版の番号と違う・版が審査中など、ビルドが無い・処理中・期限切れ・別の版のもの。

### 審査に提出する

**本物のストアへの提出は、毎回ユーザーの OK をもらってから動かす。**

1. 「調べるだけ」で、版・ビルド・画像を確かめる
2. **Run workflow** で「審査に提出」を選び、「バージョン番号」と「ビルド番号」を入れる。両方がストア側と一致したときだけ提出する
3. 緑になったら、審査待ち（`WAITING_FOR_REVIEW`）か審査中（`IN_REVIEW`）になっている。公開方法が自動の版は、審査に通るとそのまま公開される

次のときは、何も変えず理由を出して止まる。

- ビルドが付いていない・番号が違う・期限切れ・暗号化の申告が無い
- 説明文・キーワード・新機能・プロモーション用テキスト・サポートとマーケティングの URL が空か、`fastlane/metadata/` と違う
- 画像が `fastlane/screenshots/` と違う、Apple の処理が済んでいない
- サブスク `basematch.pro.monthly` が承認済みでない（下の節）
- すでに審査に出ている、却下への対応が残っている、下書きに別のものが入っている

App Store Connect の画面でこれらを直したときは、同じ内容を `main` にも入れる。違うままだと提出できない。
アプリ名・サブタイトル・プライバシーポリシーの URL・アプリのプライバシー・年齢制限・審査メモは調べないので、変えたときは画面で確かめる。

### 初めてのサブスクは画面から提出する

**広告オフのサブスク（#66）が承認されるまで、「審査に提出」は必ず止まる。** Apple は、初めてのサブスクを
[App Store Connect の画面から、アプリと一緒に提出する](https://developer.apple.com/documentation/appstoreconnectapi/submitting-subscriptions-and-subscription-groups-for-app-review)よう求めている。API で一緒に出せるとは書かれていないため、アプリだけが先に出ないように止めている。

サブスクを載せる最初の版は、ビルド・文章・画像までを GitHub から送り、提出だけを App Store Connect の画面で行う（スマホのブラウザでもよい）。

1. バージョンの画面の「アプリ内課金とサブスクリプション」で `basematch.pro.monthly` を選ぶ
2. 「審査用に追加」を押し、下書きにアプリの版・サブスク・サブスクのグループがそろっているのを見てから提出する

画面の言葉は変わることがある。詳しくは [Apple の手順](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-in-app-purchase)を見る。
承認されたあとの版からは、GitHub から提出できる。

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
STORE_VERSION=2.4.0 STORE_BUILD=45 bundle exec fastlane attach_store_build     # ビルドを付ける
STORE_VERSION=2.4.0 STORE_BUILD=45 bundle exec fastlane submit_store_version   # 審査に提出
```

画像の枚数・大きさ・透過だけを確かめるときは、鍵が無くても動く。

```bash
bundle exec ruby tools/appstore/sync_screenshots.rb --check-local
```

スクリプトを直したときは、偽のストアで確かめる。本物にはつながらず、鍵も要らない。PR ごとに Guards でも動く。

```bash
bundle exec ruby tools/appstore/test/store_tools_test.rb
```

### 失敗したとき

- **やり直しは「Re-run jobs」ではなく「Run workflow」から。** Re-run は、その実行をしたときの古い画像と文章を送る。「審査に提出」は Re-run だと止まる
- **審査に出したあとは、「調べるだけ」が赤くなる。** 画像と文章を送れないという意味で、提出の失敗ではない。ログの「公開前:」の行が `WAITING_FOR_REVIEW` か `IN_REVIEW` なら、審査に出ている
- **「何も送らずに止めました」**: 画像が無い・大きさが違うなど。ストア側は変わっていない。画像を直して `main` に入れ、もう一度実行する
- **「編集できるバージョンがありません」**: 審査中なら終わるのを待つ。公開済みの版しか無ければ「バージョンを作る」を使う
- **「作成に失敗しました」**: 続けて出る理由（英語）を見る。権限や番号で断られたときは、そこを直してからやり直す。通信が切れたときは作れている場合があるので、先に「調べるだけ」で確かめる
- **「審査待ちのため変えられません」**: 画像は消えていない。審査から取り下げるか、終わるのを待つ
- **画像の途中で止まった**: 編集中の版の画像が減っていることがある。同じものをもう一度実行すれば、消してから全部入れ直す
- **「提出の準備で失敗しました」「提出できる状態になりません」**: まだ審査には出ていない。提出の下書きが残ることがあるが、理由を直して同じ番号でもう一度実行すれば、その下書きの続きから始める
- **「提出に失敗しました」「審査待ちになったことを確かめられません」**: 提出できている場合もあるので、先に「調べるだけ」を動かし、ログの「公開前:」の行を見る。審査に出ているときにもう一度実行しても、二重には提出しない
- **下書きに版が入ったまま、画像や文章を直したい**: 「調べるだけ」で版が `READY_FOR_REVIEW` のあいだは「編集できるバージョンがありません」（「文章だけ」では英語の `Cannot find edit app store version`）と出て送れない。App Store Connect の画面で版を下書きから外してから送る
- **「終わっていない提出があります（UNRESOLVED_ISSUES）」**: 却下への対応が残っている。[Apple の手順](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/manage-a-submission-with-unresolved-issues)で、App Store Connect の画面から出し直す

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
- 初めてのサブスクの提出（アプリの新しい版と一緒に出す）

※ 古いビルドが紐づいていると iPad のスクショを要求される。
  iPhone 専用化（`TARGETED_DEVICE_FAMILY = "1"`）以降のビルドを選ぶこと。
