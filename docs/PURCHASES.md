# 広告オフの月額サブスクリプション

登録すると、アプリ内の広告がすべて消える。記録や成績などの機能は、登録しなくてもすべて使える。
無料トライアルとファミリー共有は無い。作りは個人アプリの Liftra とそろえてある。

- 商品 ID は `basematch.pro.monthly`。**App Store Connect に登録すると変えられない。** 登録するまで、購入画面には「いまは登録を受け付けられません」と出る
- 最初の審査では、商品をアプリの新しい版に添えて一緒に出す（[公式の手順](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-in-app-purchase)）。承認されるまで、Store Upload の「審査に提出」は止まる（[SCREENSHOTS.md](SCREENSHOTS.md)）
- 価格は日本で ¥250 / 月。画面には StoreKit の表示用の価格（`displayPrice`）を出し、金額をコードや文言に書かない

## 画面

入口は設定の「広告」の区画だけ。入力中の画面や広告の隣には置かず、自動でも開かない。

| 状態 | 1行目 | 押したとき |
|---|---|---|
| 登録していない | 広告を非表示にする（右に価格） | 購入画面を開く |
| 登録中 | 広告オフ：登録中 | App Store のサブスクリプションの管理画面を開く |

2行目は「購入を復元」。同意が必要な地域では、その下に「広告のプライバシー設定」が並ぶ。登録中の人には、起動し直すと出ない（広告も同意の確認も止めているため）。

購入画面には、審査で求められるもの（商品の名前・期間・価格・自動更新・解約方法・復元・利用規約・プライバシーポリシー）がそろっている。文言を変えるときに落とさない。
利用規約は Apple の標準の使用許諾契約を使い、独自には作らない。

## 作り

`BaseMatch/Core/Purchases/` にある。

- `AdFreeStoreClient`: StoreKit 2 の呼び出し。署名を確かめられない取引は認めない
- `AdFreeStore`: 登録の状態。「まだ確かめていない」「登録中」「登録なし」の3つを持つ
- 広告を出すのは「登録なし」と分かったときだけ。それまでは、広告の SDK も、同意（UMP）と追跡（ATT）の確認も始めない。判定は `AdsGate` の `allowsAds` に集めてある
- 「登録中」だけは端末に覚えておき、次の起動の最初から使う。圏外で起動しても広告が一瞬出ない。覚えた値はつなぎで、起動のたびと前面に戻るたびに `Transaction.currentEntitlements` で確かめ直す
- 更新・返金・承認待ち（Ask to Buy）の成立は `Transaction.updates` で受け取る
- **期限切れは、アプリが問い合わせるまで StoreKit から知らせが来ない。** 前面に戻るたびの確認で拾う。開いたままなら、次に戻ったときに広告が戻る

`AppStore` という名前は、このアプリのデータを持つ型（`Domain/AppStore.swift`）と重なる。StoreKit の方は `StoreKit.AppStore` と書く。

## 偽の決済で試す

`BaseMatchTests/StoreKit/BaseMatch.storekit` は、Xcode の中だけで使う偽の App Store の設定。お金はかからない。

- Xcode で Run（⌘R）すると使われるよう、`BaseMatch` スキームの Run に指定してある。期限切れや返金は、Xcode の Debug → StoreKit → Manage Transactions で起こす
- `simctl launch` や、ホーム画面のアイコンから開いたときは使われない
- 自動テストは `BaseMatchTests/StoreKit/AdFreeStoreKitTests.swift` と `BaseMatchUITests/AdFreeSubscriptionTests.swift`。同じ設定を `SKTestSession` で読む
- iOS 26.5 のシミュレータでは、コマンドから動かすと商品が1つも返らない（2026-12-31 に確認）ため、iOS 27 より前ではこのテストを飛ばす
- 作ったばかりの iOS 27.0 のシミュレータでは、最初の購入だけ返ってこず、テストが60秒で時間切れになる。端末を起動した直後にも、最初の購入の取引が終わっていないと見えて落ちたことがある。どちらも、もう一度動かすと通る
- **CI では単体テストの側（`AdFreeStoreKitTests`）を飛ばし、UI テストは動かしていない。`Core/Purchases` か `BaseMatchTests/StoreKit/` を変えたら、手元の iOS 27 のシミュレータで両方を動かす。** CI の iOS 27.0 では全体が30分たっても終わらず、27.2 では最初の購入が時間切れになり、自動更新のテストは2回とも失敗した（2027-01-01、Xcode 27.1）。GitHub の環境（`20261216.0451.1`）にシミュレータが重くなる[不具合](https://github.com/actions/runner-images/issues/15609)があり、そのせいかもしれない。直った版が出たら試し直す
- テストのターゲットにだけ入れてあり、アプリには入らない。`BaseMatch/` の下には置かない（置くとアプリに入る）

価格や名前をここで変えても、本物の App Store には反映されない。App Store Connect 側も合わせて変える。

## ストアの説明文

`fastlane/metadata/*/description.txt` にも、自動更新の説明と、利用規約・プライバシーポリシーのリンクが要る。リンクの URL は `AdFreeSubscription.termsOfUseURL` と `settings.privacyPolicyURL`（`Localizable.xcstrings`）と同じにする。
