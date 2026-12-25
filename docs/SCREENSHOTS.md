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

## 3. App Store Connect へ登録する

### 認証情報

```bash
export APP_STORE_CONNECT_KEY_ID="..."
export APP_STORE_CONNECT_ISSUER_ID="..."
export APP_STORE_CONNECT_API_KEY="$(cat /path/to/AuthKey_XXXX.p8)"
```

### 掲載テキスト

```bash
bundle exec fastlane upload_text_only
```

### スクリーンショット

```bash
bundle exec ruby tools/appstore/sync_screenshots.rb
```

**fastlane の `deliver` は使わないこと。** `overwrite_screenshots` は削除直後に
アップロードを始めるため、ASC 側の反映が間に合わず「アップロードされていない」と
誤判定してリトライし、毎回二重に登録される。`sync_screenshots` オプションも beta
実装で、既存分があると `Retried uploading screenshots 0` のまま失敗する。

`tools/appstore/sync_screenshots.rb` は削除 → 0枚になるまで待機 →
アップロード → 検証を順に行うため、この問題が起きない。

合成した画像を `fastlane/screenshots/` の `ja/`（日本語）と `en-US/`（英語）へ写してから実行する。
フォルダにある PNG が、名前の順にすべて登録される。
前の画像はファイル名が違うと残るので、置き換える前に消しておく。

## 素材の置き場所

| 対象 | 場所 | git |
|---|---|---|
| 掲載テキスト | `fastlane/metadata/` | 追跡する |
| スクリーンショット | `fastlane/screenshots/` | 除外（約10MB） |
| 審査担当者向け連絡先 | `fastlane/metadata/review_information/` | 除外（個人情報） |

スクショのマスターは `~/dev/personal/screen_shot/BaseMatch/` にも置いてある。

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
