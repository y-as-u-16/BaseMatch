import StoreKit
import SwiftUI

/// 広告オフの行から開く画面。`List` の行は画面の外で消えることがあるため、行ではなく `List` 全体に付ける。
struct AdFreePresentation {
    var isShowingPaywall = false
    var isManagingSubscription = false
    var notice: AdFreeNotice?
}

/// 設定画面の「広告」の区画に置く、広告オフの入口と復元（#66）。
struct AdFreeSettingsRows: View {
    let store: AdFreeStore
    @Binding var presentation: AdFreePresentation

    var body: some View {
        statusRow
            .foregroundStyle(.primary)
        Button {
            Task { presentation.notice = await store.restore().notice }
        } label: {
            // 中身が空の LabeledContent は VoiceOver で名前が読まれないので、使わない。
            HStack {
                Text(L10n.adFreeRestore)
                Spacer()
                if store.activity == .restoring { ProgressView() }
            }
        }
        .foregroundStyle(.primary)
        .disabled(store.isBusy)
        .accessibilityIdentifier("restorePurchases")
    }

    @ViewBuilder private var statusRow: some View {
        if store.isAdFree {
            Button { presentation.isManagingSubscription = true } label: { Text(L10n.adFreeSubscribed) }
                .accessibilityHint(Text(L10n.adFreeManageHint))
                .accessibilityIdentifier("manageAdFree")
        } else {
            Button { presentation.isShowingPaywall = true } label: {
                if let offer = store.offer {
                    LabeledContent {
                        Text(L10n.adFreePrice(offer.displayPrice))
                    } label: {
                        Text(L10n.adFreeRemoveAds)
                    }
                } else {
                    Text(L10n.adFreeRemoveAds)
                }
            }
            .disabled(store.isBusy)
            .accessibilityIdentifier("removeAds")
        }
    }
}

extension View {
    func adFreePresentation(_ presentation: Binding<AdFreePresentation>, store: AdFreeStore) -> some View {
        task { await store.loadOffer() }
            .sheet(isPresented: presentation.isShowingPaywall) { AdFreePaywallView(store: store) }
            .manageSubscriptionsSheet(isPresented: presentation.isManagingSubscription)
            .adFreeNotice(presentation.notice)
    }
}
