# BaseMatch（草野球マッチ）

草野球・ソフトボールの試合記録アプリ。打席と登板を記録すると、打率・出塁率・OPS・防御率・WHIP を自動で計算する。

アカウント登録は不要で、試合や選手の記録は端末内にのみ保存される。見返す画面に AdMob のバナー広告を出し、月額のサブスクリプションで消せる。

## 動作環境

- iOS 17.0 以降（iPhone 専用）
- Xcode 27 / Swift 6

## 構成

```
BaseMatch/
├── Core/        テーマ、多言語、共通部品、広告、購入
├── Domain/      成績計算とアプリ状態（AppStore）
├── Models/      SwiftData モデル
└── Features/    画面（Home / Games / Stats / Settings / MyTeam）
```

MV（Model-View）パターンを採る。`@Observable` な `AppStore` を `@Environment` で配り、ViewModel は置かない。Apple の SwiftData サンプルと同じ構成。

## ビルドとテスト

```bash
xcodebuild -project BaseMatch.xcodeproj -scheme BaseMatch \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max' build

xcodebuild test -project BaseMatch.xcodeproj -scheme BaseMatch \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max' \
  -only-testing:BaseMatchTests
```

成績計算は仕様が細かいため、テストで固定してある（39件）。`Domain/StatsCalculator.swift` を触るときは必ずテストを通すこと。

## CI/CD

- **CI**: PR ごとにビルドとテスト。文書だけの変更ならテストを飛ばして合格にする（`.github/workflows/ci-main.yml`）
- **Guards**: 機密情報の混入と依存方向、ストアの操作を偽のストアで検査（`.github/workflows/guards.yml`）
- **CD**: TestFlight へ配信。main にマージしても動かない。配信するときは、GitHub の Actions で「CD」→「Run workflow」を押すか、`gh workflow run cd.yml --ref main` を実行する（`.github/workflows/cd.yml`）
- **Store Upload**: ストアの次のバージョンを作り、画像と説明文を送り、ビルドを付けて審査に出す。手動だけ。使い方は [docs/SCREENSHOTS.md](docs/SCREENSHOTS.md)（`.github/workflows/store-upload.yml`）

証明書は fastlane match で管理する。

fastlane をローカルで動かすには Team ID が要る。CI では GitHub Secrets から供給される。

```bash
echo 'FASTLANE_TEAM_ID=<Apple Developer の Team ID>' > .env
```

Release ビルドには `Config/Release.xcconfig` が要る（コミットしない）。

```bash
cp Config/Release.xcconfig.example Config/Release.xcconfig
```

## ドキュメント

| ファイル | 内容 |
|---|---|
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | 設計。フォルダの役割、データの持ち方と保存の流れ、設計の検査 |
| [docs/MIGRATION_SPEC.md](docs/MIGRATION_SPEC.md) | Flutter 版からの移行仕様。成績計算ロジックの詳細 |
| [docs/DESIGN_SPEC.md](docs/DESIGN_SPEC.md) | UI デザイン方針とカラー定義 |
| [docs/ADS.md](docs/ADS.md) | 広告の置き場所、AdMob の ID、同意の順番、集めるデータ |
| [docs/PURCHASES.md](docs/PURCHASES.md) | 広告オフの月額サブスクリプション。作りと、偽の決済での試し方 |
| [docs/SCREENSHOTS.md](docs/SCREENSHOTS.md) | App Store 掲載画像の作り方と、画像・説明文の送り方、審査への出し方 |
| [PRIVACY.md](PRIVACY.md) | 旧プライバシーポリシー（2.2.0 以前のアプリがリンクしている。最新は[紹介サイト](https://y-as-u-16.github.io/privacy/basematch/)） |

## ライセンス

MIT
