import Testing

@testable import BaseMatch

@Suite("投手成績の入力規則")
struct PitchingInputRulesTests {
    @Test("失点を自責点より下げると、自責点も同じだけまで下がる")
    func loweringRunsLowersEarnedRuns() {
        let result = PitchingInputRules.settingRuns(1, earnedRuns: 2)
        #expect(result.runs == 1)
        #expect(result.earnedRuns == 1)
    }

    @Test("失点を上げても自責点は変わらない")
    func raisingRunsKeepsEarnedRuns() {
        let result = PitchingInputRules.settingRuns(4, earnedRuns: 2)
        #expect(result.runs == 4)
        #expect(result.earnedRuns == 2)
    }

    @Test("自責点を失点より上げると、失点も同じだけまで上がる")
    func raisingEarnedRunsRaisesRuns() {
        let result = PitchingInputRules.settingEarnedRuns(3, runs: 2)
        #expect(result.runs == 3)
        #expect(result.earnedRuns == 3)
    }

    @Test("投球回の＋は次の回の区切りまで上げる", arguments: [(3, 6), (4, 6), (5, 6), (6, 9), (98, 99)])
    func increasedOuts(outs: Int, expected: Int) {
        #expect(PitchingInputRules.increasedOuts(outs) == expected)
    }

    @Test("投球回の－は端数があればその回の区切りまで下げ、最小は 1 アウト", arguments: [(6, 3), (4, 3), (5, 3), (3, 1), (2, 1), (1, 1)])
    func decreasedOuts(outs: Int, expected: Int) {
        #expect(PitchingInputRules.decreasedOuts(outs) == expected)
    }

    @Test("端数を選んでも回は変わらない", arguments: [(1, 3, 4), (0, 5, 3), (2, 4, 5), (2, 1, 2), (0, 2, 1), (2, 99, 99)])
    func settingExtraOuts(extra: Int, outs: Int, expected: Int) {
        #expect(PitchingInputRules.settingExtraOuts(extra, outs: outs) == expected)
    }

    @Test("記録できない投球回になる端数は選べない", arguments: [(1, [1, 2]), (2, [1, 2]), (3, [0, 1, 2]), (99, [0])])
    func extraOutsChoices(outs: Int, expected: [Int]) {
        #expect(PitchingInputRules.extraOutsChoices(outs: outs) == expected)
    }
}
