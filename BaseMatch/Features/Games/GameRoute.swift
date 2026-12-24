import SwiftUI

/// go_router のパス定義に相当する画面遷移。
enum GameRoute: Hashable {
    case create(date: Date)
    case edit(gameId: String)
    case detail(gameId: String)
    case plateAppearanceInput(gameId: String)
    case pitchingInput(gameId: String)
    case plateAppearanceEdit(recordId: String)
    case pitchingEdit(recordId: String)

    @ViewBuilder
    func destination() -> some View {
        switch self {
        case let .create(date):
            CreateGameView(initialDate: date)
        case let .edit(gameId):
            CreateGameView(editGameId: gameId)
        case let .detail(gameId):
            GameDetailView(gameId: gameId)
        case let .plateAppearanceInput(gameId):
            PlateAppearanceInputView(gameId: gameId)
        case let .pitchingInput(gameId):
            PitchingInputView(gameId: gameId)
        case let .plateAppearanceEdit(recordId):
            PlateAppearanceInputView(editRecordId: recordId)
        case let .pitchingEdit(recordId):
            PitchingInputView(editRecordId: recordId)
        }
    }
}

private struct OpenCreatedGameKey: EnvironmentKey {
    static let defaultValue: ((String) -> Void)? = nil
}

extension EnvironmentValues {
    /// 作成画面から、作った試合の詳細へ進む。NavigationPath を持つ画面が差し込む。
    var openCreatedGame: ((String) -> Void)? {
        get { self[OpenCreatedGameKey.self] }
        set { self[OpenCreatedGameKey.self] = newValue }
    }
}

extension View {
    /// 作成直後は打席を入れたい場面が多いため、作成画面を試合詳細に差し替える。
    /// 戻るで作成画面に戻すと、もう一度作成して二重登録を招く。
    func opensCreatedGame(in path: Binding<NavigationPath>) -> some View {
        environment(\.openCreatedGame) { gameId in
            path.wrappedValue.removeLast()
            path.wrappedValue.append(GameRoute.detail(gameId: gameId))
        }
    }
}
