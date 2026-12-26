import SwiftUI

struct EmptyStateView: View {
    let systemImage: String
    let title: LocalizedStringResource
    var subtitle: LocalizedStringResource?
    var actionLabel: LocalizedStringResource?
    var action: (() -> Void)?

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            if let subtitle {
                Text(subtitle)
            }
        } actions: {
            if let actionLabel, let action {
                Button(action: action) {
                    Text(actionLabel).fontWeight(.semibold)
                }
                .primaryActionStyle()
                .controlSize(.large)
            }
        }
    }
}

/// 数字と見出しの組。横に並べて使う。
struct MetricView: View {
    let value: String
    let label: LocalizedStringResource

    var body: some View {
        VStack(spacing: Spacing.hairline) {
            Text(value)
                .scoreFont(32)
                .contentTransition(.numericText())
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// `MetricView` の横並び。大きい文字では数字が入りきらないため縦に積む。
struct MetricRow<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @ViewBuilder let content: Content

    var body: some View {
        let layout = dynamicTypeSize >= .xxxLarge
            ? AnyLayout(VStackLayout(spacing: Spacing.sm))
            : AnyLayout(HStackLayout(alignment: .lastTextBaseline))
        layout { content }
    }
}

/// 標準の Stepper に、大きめの数字を添えた行。
struct CountStepper: View {
    let label: LocalizedStringResource
    let value: Int
    /// 数字だけでは伝わらないとき（「5回1/3」など）の表示。
    var valueText: LocalizedStringResource?
    /// 端まで来た側は nil を渡し、ボタンを無効にする。
    let onIncrease: (() -> Void)?
    let onDecrease: (() -> Void)?

    var body: some View {
        Stepper(label: {
            LabeledContent {
                Group {
                    if let valueText {
                        Text(valueText)
                    } else {
                        Text(verbatim: "\(value)")
                    }
                }
                .scoreFont(26)
                .foregroundStyle(.primary)
                .contentTransition(.numericText())
                .animation(.smooth, value: value)
                .padding(.trailing, Spacing.xs)
            } label: {
                Text(label)
            }
        }, onIncrement: onIncrease, onDecrement: onDecrease)
        .sensoryFeedback(.selection, trigger: value)
    }
}

/// 選手名の行。名簿から選べるようにしつつ、名簿に無い名前も直接入力できる。
struct PlayerNameRow: View {
    let label: LocalizedStringResource
    @Binding var name: String
    let candidates: [String]

    var body: some View {
        LabeledContent {
            HStack(spacing: 0) {
                TextField(String(localized: label), text: $name)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(.primary)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)

                if !candidates.isEmpty {
                    Menu {
                        ForEach(candidates, id: \.self) { candidate in
                            Button(candidate) { name = candidate }
                        }
                    } label: {
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.footnote.weight(.semibold))
                            .frame(width: Layout.minTapTarget, height: Layout.minTapTarget)
                            .contentShape(.rect)
                    }
                    .padding(.trailing, -Spacing.sm)
                    .accessibilityLabel(L10n.playerSectionTitle)
                    .accessibilityIdentifier("playerPicker")
                }
            }
        } label: {
            Text(label)
        }
    }
}

extension Binding {
    /// Optional の有無を isPresented に橋渡しする。
    /// 削除確認のたびに同じ get/set を書いていたため共通化した。
    static func isPresent<Wrapped>(_ value: Binding<Wrapped?>) -> Binding<Bool> {
        Binding<Bool>(
            get: { value.wrappedValue != nil },
            set: { if !$0 { value.wrappedValue = nil } }
        )
    }
}

/// 操作に失敗したら、画面に出す理由を返す。成功なら nil なので、代入すれば前の失敗の文言も消える。
func failureMessage(of operation: () throws -> Void) -> LocalizedStringResource? {
    do {
        try operation()
        return nil
    } catch {
        return LocalizedStringResource(stringLiteral: error.localizedDescription)
    }
}

extension View {
    /// 入力の誤りや操作の失敗を伝え、画面と入力はそのまま残す。
    func messageAlert(_ message: Binding<LocalizedStringResource?>) -> some View {
        alert(message.wrappedValue ?? "", isPresented: .isPresent(message)) {}
    }
}

/// 下のツールバーで、副ボタンを左端・主ボタンを右端に分ける隙間。
@ToolbarContentBuilder
var bottomBarSpacer: some ToolbarContent {
    if #available(iOS 26, *) {
        ToolbarSpacer(.flexible, placement: .bottomBar)
    } else {
        ToolbarItem(placement: .bottomBar) { Spacer() }
    }
}
