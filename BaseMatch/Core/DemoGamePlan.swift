/// 掲載画像に写るデモ試合の台本。
/// 野球として矛盾しないこと（アウト数・打順・打点と得点の一致）は DemoDataSeederTests が見張る。
struct DemoGamePlan {
    let dayOffset: Int
    /// `DemoNames` の opponents / venues の何番目か。
    let opponent: Int
    let venue: Int
    let isMyTeamHome: Bool
    let opponentRuns: [Int]
    /// 回ごとの打席。打者は1番から順に回る。
    let innings: [[DemoAtBat]]
    let pitching: [DemoPitching]

    var myRuns: [Int] {
        innings.map { $0.reduce(0) { $0 + $1.rbi } }
    }
}

struct DemoAtBat {
    let detail: PlateAppearanceResultDetail
    let rbi: Int

    init(_ detail: PlateAppearanceResultDetail, rbi: Int = 0) {
        self.detail = detail
        self.rbi = rbi
    }
}

struct DemoPitching {
    /// `DemoNames` の pitchers の何番目か。
    let pitcher: Int
    let outs: Int
    let runs: Int
    let earnedRuns: Int
    let hits: Int
    let walks: Int
    let strikeouts: Int
    let homeRuns: Int
}

extension DemoGamePlan {
    /// 後攻のチームが勝つ試合は置かない。最終回の裏が無く、7回分の得点がそろわない。
    static let all: [DemoGamePlan] = [
        // カレンダーの初期選択日は当日。掲載画像でカードを見せるため当日に1試合置く。
        .init(
            dayOffset: 0, opponent: 0, venue: 0, isMyTeamHome: false,
            opponentRuns: [0, 1, 0, 0, 0, 1, 0],
            innings: [
                [.init(.double), .init(.single, rbi: 1), .init(.k), .init(.single), .init(.sacFly, rbi: 1), .init(.ground)],
                [.init(.fly), .init(.bb), .init(.dp)],
                [.init(.line), .init(.hr, rbi: 1), .init(.ground), .init(.fly)],
                [.init(.single), .init(.k), .init(.ground), .init(.fly)],
                [.init(.bb), .init(.single), .init(.fly), .init(.double, rbi: 2), .init(.k), .init(.ground)],
                [.init(.ground), .init(.single), .init(.k), .init(.fly)],
                [.init(.bb), .init(.ground), .init(.single, rbi: 1), .init(.dp)],
            ],
            pitching: [
                .init(pitcher: 0, outs: 21, runs: 2, earnedRuns: 2, hits: 5, walks: 1, strikeouts: 8, homeRuns: 0),
            ]
        ),
        .init(
            dayOffset: -9, opponent: 1, venue: 1, isMyTeamHome: true,
            opponentRuns: [0, 2, 0, 0, 2, 1, 0],
            innings: [
                [.init(.single), .init(.ground), .init(.single, rbi: 1), .init(.k), .init(.fly)],
                [.init(.single), .init(.k), .init(.fly), .init(.ground)],
                [.init(.ground), .init(.bb), .init(.fly), .init(.fly)],
                [
                    .init(.double), .init(.k), .init(.single, rbi: 1),
                    .init(.double, rbi: 1), .init(.ground), .init(.fly),
                ],
                [.init(.single), .init(.k), .init(.dp)],
                [.init(.ground), .init(.fly), .init(.line)],
                [.init(.k), .init(.single), .init(.k), .init(.fly)],
            ],
            pitching: [
                .init(pitcher: 0, outs: 15, runs: 4, earnedRuns: 3, hits: 7, walks: 2, strikeouts: 4, homeRuns: 1),
                .init(pitcher: 1, outs: 6, runs: 1, earnedRuns: 1, hits: 2, walks: 0, strikeouts: 3, homeRuns: 0),
            ]
        ),
        .init(
            dayOffset: -16, opponent: 2, venue: 2, isMyTeamHome: false,
            opponentRuns: [0, 1, 0, 0, 3, 0, 0],
            innings: [
                [.init(.bb), .init(.single), .init(.ground), .init(.hr, rbi: 3), .init(.k), .init(.fly)],
                [.init(.k), .init(.ground), .init(.single), .init(.fly)],
                [.init(.line), .init(.single), .init(.dp)],
                [
                    .init(.single), .init(.sacBunt), .init(.double, rbi: 1),
                    .init(.fly), .init(.single, rbi: 1), .init(.ground),
                ],
                [.init(.fly), .init(.k), .init(.bb), .init(.ground)],
                [.init(.single), .init(.fly), .init(.bb), .init(.k), .init(.triple, rbi: 2), .init(.ground)],
                [.init(.ground), .init(.single), .init(.fly), .init(.line)],
            ],
            pitching: [
                .init(pitcher: 1, outs: 15, runs: 4, earnedRuns: 3, hits: 7, walks: 2, strikeouts: 4, homeRuns: 1),
                .init(pitcher: 2, outs: 6, runs: 0, earnedRuns: 0, hits: 1, walks: 0, strikeouts: 2, homeRuns: 0),
            ]
        ),
        .init(
            dayOffset: -38, opponent: 3, venue: 2, isMyTeamHome: true,
            opponentRuns: [1, 0, 0, 2, 0, 0, 2],
            innings: [
                [.init(.ground), .init(.single), .init(.fly), .init(.k)],
                [
                    .init(.bb), .init(.ground), .init(.single, rbi: 1),
                    .init(.fly), .init(.double, rbi: 1), .init(.line),
                ],
                [.init(.fly), .init(.ground), .init(.single), .init(.k)],
                [.init(.fly), .init(.ground), .init(.k)],
                [.init(.fly), .init(.single), .init(.k), .init(.ground)],
                [
                    .init(.hr, rbi: 1), .init(.single), .init(.k), .init(.double, rbi: 1),
                    .init(.single, rbi: 1), .init(.fly), .init(.ground),
                ],
                [.init(.ground), .init(.double), .init(.fly), .init(.k)],
            ],
            pitching: [
                .init(pitcher: 0, outs: 18, runs: 3, earnedRuns: 2, hits: 6, walks: 2, strikeouts: 5, homeRuns: 1),
                .init(pitcher: 2, outs: 3, runs: 2, earnedRuns: 1, hits: 2, walks: 1, strikeouts: 1, homeRuns: 0),
            ]
        ),
        .init(
            dayOffset: -45, opponent: 4, venue: 3, isMyTeamHome: false,
            opponentRuns: [0, 0, 0, 1, 0, 0, 0],
            innings: [
                [.init(.single), .init(.fly), .init(.k), .init(.ground)],
                [
                    .init(.single), .init(.bb), .init(.fly), .init(.single, rbi: 1),
                    .init(.k), .init(.double, rbi: 2), .init(.line),
                ],
                [.init(.fly), .init(.single), .init(.fly), .init(.k)],
                [.init(.ground), .init(.ground), .init(.fly)],
                [
                    .init(.single), .init(.single), .init(.bb), .init(.single, rbi: 2),
                    .init(.k), .init(.sacFly, rbi: 1), .init(.double, rbi: 1), .init(.ground),
                ],
                [.init(.fly), .init(.k), .init(.double), .init(.fly)],
                [.init(.bb), .init(.ground), .init(.single, rbi: 1), .init(.fly), .init(.fly)],
            ],
            pitching: [
                .init(pitcher: 1, outs: 21, runs: 1, earnedRuns: 0, hits: 3, walks: 1, strikeouts: 9, homeRuns: 0),
            ]
        ),
    ]
}
