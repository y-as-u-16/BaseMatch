fastlane documentation
----

# Installation

Make sure you have the latest version of the Xcode command line tools installed:

```sh
xcode-select --install
```

For _fastlane_ installation instructions, see [Installing _fastlane_](https://docs.fastlane.tools/#installing-fastlane)

# Available Actions

## iOS

### ios next_build_number

```sh
[bundle exec] fastlane ios next_build_number
```

TestFlight の最新ビルド番号 + 1 を返す

ビルド番号は CI の実行回数から採らない。re-run で値が変わらず、

同じ番号で再アップロードして必ず弾かれるため。

### ios setup_certificates

```sh
[bundle exec] fastlane ios setup_certificates
```

証明書とプロファイルを新規作成して certificates リポジトリへ保存する

ローカルの Mac で最初に一度だけ実行する。CI は readonly のため作成できない。

### ios beta

```sh
[bundle exec] fastlane ios beta
```

TestFlight へ配信する

### ios check_store_listing

```sh
[bundle exec] fastlane ios check_store_listing
```

App Store Connect の版・ビルド・提出の状態と、画像と文章を送れるかを調べる（何も変えない）

鍵に書き換えの権限があるかまでは分からない。

### ios create_store_version

```sh
[bundle exec] fastlane ios create_store_version
```

App Store Connect に新しいバージョンを作る。番号は環境変数 STORE_VERSION で渡す

公開前のバージョンがあるときは何もしない。審査への提出やビルドの選択はしない。

### ios attach_store_build

```sh
[bundle exec] fastlane ios attach_store_build
```

公開前のバージョンにビルドを付ける。番号は環境変数 STORE_VERSION と STORE_BUILD で渡す

審査には提出しない。

### ios submit_store_version

```sh
[bundle exec] fastlane ios submit_store_version
```

公開前のバージョンを審査に提出する。番号は環境変数 STORE_VERSION と STORE_BUILD で渡す

ストア側の版と付いているビルドが、両方の番号と一致したときだけ提出する。

### ios upload_metadata

```sh
[bundle exec] fastlane ios upload_metadata
```

掲載テキストとスクリーンショットを App Store Connect へアップロードする

審査には提出しない。内容を確認してから submit_store_version か ASC の画面で提出すること。

### ios upload_screenshots_only

```sh
[bundle exec] fastlane ios upload_screenshots_only
```

スクリーンショットだけを手元の画像と置き換える（掲載テキストは触らない）

deliver は使わない。削除の反映を待たずに送り、二重に登録されるため。

### ios upload_text_only

```sh
[bundle exec] fastlane ios upload_text_only
```

掲載テキストだけを更新する（スクショは触らない）

文言の微調整を繰り返すときはこちらが速い。

----

This README.md is auto-generated and will be re-generated every time [_fastlane_](https://fastlane.tools) is run.

More information about _fastlane_ can be found on [fastlane.tools](https://fastlane.tools).

The documentation of _fastlane_ can be found on [docs.fastlane.tools](https://docs.fastlane.tools).
