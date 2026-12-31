import StoreKit
import SwiftUI

/// 広告オフの月額サブスクリプションの購入画面（#66）。
struct AdFreePaywallView: View {
    let store: AdFreeStore
    @Environment(\.purchase) private var purchase
    @Environment(\.dismiss) private var dismiss
    @State private var notice: AdFreeNotice?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    introduction
                    offerSection
                    restoreButton
                    if let offer = store.offer { terms(offer) }
                    links
                }
                .padding(Spacing.md)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.closeButton, systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly)
                        .disabled(store.activity == .purchasing)
                        .accessibilityIdentifier("closePaywall")
                }
            }
        }
        // 閉じたあとに Apple の確認画面だけが出たり、結果の知らせが消えたりするのを防ぐ。
        .interactiveDismissDisabled(store.activity == .purchasing)
        .task { await store.loadOffer() }
        // 承認待ちだった購入が、画面を開いている間に成立することもある。
        .onChange(of: store.isAdFree) { _, isAdFree in
            if isAdFree { dismiss() }
        }
        .adFreeNotice($notice)
    }

    private var introduction: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(L10n.adFreeHeadline)
                .font(.title.bold())
                .accessibilityAddTraits(.isHeader)
            Text(L10n.adFreeDescription)
                .foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var offerSection: some View {
        switch store.offerState {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: Layout.minTapTarget)
        case .unavailable:
            unavailableCard
        case .available(let offer):
            VStack(spacing: Spacing.md) {
                priceCard(offer)
                subscribeButton(offer)
            }
        }
    }

    private func priceCard(_ offer: AdFreeOffer) -> some View {
        GroupBox {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(L10n.adFreePrice(offer.displayPrice))
                    .scoreFont(40, relativeTo: .largeTitle)
                Text(L10n.adFreeCancelAnytime)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }

    private func subscribeButton(_ offer: AdFreeOffer) -> some View {
        Button {
            Task { notice = await store.purchase(using: { try await purchase($0) }).notice }
        } label: {
            HStack(spacing: Spacing.xs) {
                if store.activity == .purchasing { ProgressView() }
                Text(L10n.adFreeSubscribe(offer.displayPrice))
                    .fontWeight(.semibold)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
        .primaryActionStyle()
        .controlSize(.large)
        .disabled(store.isBusy)
        .accessibilityIdentifier("subscribeAdFree")
    }

    private func terms(_ offer: AdFreeOffer) -> some View {
        Text(L10n.adFreeTerms(offer.name))
            .font(.footnote)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var unavailableCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text(L10n.adFreeUnavailable)
                    .fixedSize(horizontal: false, vertical: true)
                Button { Task { await store.retryLoadingOffer() } } label: {
                    Text(L10n.retryButton).frame(minHeight: Layout.minTapTarget)
                }
                .accessibilityIdentifier("retryAdFreeOffer")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var restoreButton: some View {
        Button {
            Task {
                let outcome = await store.restore()
                // 見つかったときは画面を閉じ、設定画面が登録中に変わって伝わる。
                if outcome != .restored { notice = outcome.notice }
            }
        } label: {
            HStack(spacing: Spacing.xs) {
                if store.activity == .restoring { ProgressView() }
                Text(L10n.adFreeRestore)
            }
            .frame(maxWidth: .infinity, minHeight: Layout.minTapTarget)
            .contentShape(.rect)
        }
        .disabled(store.isBusy)
        .accessibilityIdentifier("restoreInPaywall")
    }

    private var links: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.lg) { linkItems }
            VStack(spacing: Spacing.xs) { linkItems }
        }
        .font(.footnote)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var linkItems: some View {
        link(L10n.adFreeTermsOfUse, destination: AdFreeSubscription.termsOfUseURL)
        link(L10n.settingsPrivacyPolicy, destination: L10n.privacyPolicyURL)
    }

    private func link(_ title: LocalizedStringResource, destination: URL) -> some View {
        Link(destination: destination) {
            Text(title)
                .underline()
                .frame(minHeight: Layout.minTapTarget)
                .contentShape(.rect)
        }
        .accessibilityHint(Text(L10n.opensInBrowserHint))
    }
}
