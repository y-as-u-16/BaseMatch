import SwiftUI

/// 購入と復元の結果のうち、画面の変化だけでは伝わらないものを知らせる文言。
struct AdFreeNotice: Equatable {
    let title: LocalizedStringResource
    let message: LocalizedStringResource
}

extension AdFreePurchaseOutcome {
    /// 成立したときは画面が登録中に変わり、やめたときは本人が分かっているので、何も出さない。
    var notice: AdFreeNotice? {
        switch self {
        case .purchased, .cancelled: nil
        case .pending: AdFreeNotice(title: L10n.adFreePendingTitle, message: L10n.adFreePendingMessage)
        case .notAllowed: AdFreeNotice(title: L10n.adFreeNotAllowedTitle, message: L10n.adFreeNotAllowedMessage)
        case .failed: AdFreeNotice(title: L10n.adFreeFailedTitle, message: L10n.adFreeFailedMessage)
        }
    }
}

extension AdFreeRestoreOutcome {
    var notice: AdFreeNotice? {
        switch self {
        case .cancelled: nil
        case .restored: AdFreeNotice(title: L10n.adFreeRestoredTitle, message: L10n.adFreeRestoredMessage)
        case .nothingToRestore:
            AdFreeNotice(title: L10n.adFreeNothingToRestoreTitle, message: L10n.adFreeNothingToRestoreMessage)
        case .failed: AdFreeNotice(title: L10n.adFreeRestoreFailedTitle, message: L10n.adFreeRestoreFailedMessage)
        }
    }
}

extension View {
    func adFreeNotice(_ notice: Binding<AdFreeNotice?>) -> some View {
        alert(
            notice.wrappedValue?.title ?? "",
            isPresented: .isPresent(notice),
            presenting: notice.wrappedValue
        ) { _ in
        } message: {
            Text($0.message)
        }
    }
}
