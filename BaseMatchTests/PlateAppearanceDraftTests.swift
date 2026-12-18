import Testing

@testable import BaseMatch

@Suite("打席入力の下書き")
struct PlateAppearanceDraftTests {
    @Test("次の打席へはイニングを引き継ぎ、打点と結果は消す")
    func nextKeepsInningAndResetsResult() {
        let draft = PlateAppearanceDraft(
            batterName: "田中",
            inning: 4,
            rbi: 2,
            selected: PlateAppearanceResultOption(type: .hit, detail: .double)
        )

        let next = draft.next(roster: [])

        #expect(next.inning == 4)
        #expect(next.rbi == 0)
        #expect(next.selected == nil)
    }

    @Test("名簿に載っている打者なら、名簿の次の選手にする")
    func nextBatterFollowsRoster() {
        let roster = ["田中", "鈴木", "佐藤"]

        #expect(PlateAppearanceDraft.nextBatter(after: "田中", roster: roster) == "鈴木")
        #expect(PlateAppearanceDraft.nextBatter(after: " 鈴木 ", roster: roster) == "佐藤")
    }

    @Test("名簿の最後の選手の次は先頭に戻る")
    func nextBatterWrapsAround() {
        #expect(PlateAppearanceDraft.nextBatter(after: "佐藤", roster: ["田中", "佐藤"]) == "田中")
    }

    @Test("名簿に無い打者は同じ名前を残す")
    func nextBatterKeepsUnknownName() {
        #expect(PlateAppearanceDraft.nextBatter(after: "自分", roster: ["田中"]) == "自分")
        #expect(PlateAppearanceDraft.nextBatter(after: "自分", roster: []) == "自分")
        #expect(PlateAppearanceDraft.nextBatter(after: "", roster: ["田中"]) == "")
    }
}

@Suite("打席結果の選択")
struct PlateAppearanceDraftSelectTests {
    @Test("本塁打を選ぶと打点が最低 1 になる")
    func homeRunSetsAtLeastOneRBI() {
        var draft = PlateAppearanceDraft(batterName: "田中")
        draft.select(PlateAppearanceResultOption(type: .hit, detail: .hr))
        #expect(draft.rbi == 1)

        draft.rbi = 3
        draft.select(PlateAppearanceResultOption(type: .hit, detail: .hr))
        #expect(draft.rbi == 3)
    }

    @Test("本塁打以外では打点を変えない")
    func otherResultsKeepRBI() {
        var draft = PlateAppearanceDraft(batterName: "田中")
        draft.select(PlateAppearanceResultOption(type: .hit, detail: .single))
        #expect(draft.rbi == 0)
    }
}

@Suite("打点の減らし方")
struct PlateAppearanceDraftRBITests {
    @Test("本塁打を選んでいる間は、打点を 1 より下げられない")
    func homeRunKeepsAtLeastOneRBI() {
        var draft = PlateAppearanceDraft(batterName: "田中")
        draft.select(PlateAppearanceResultOption(type: .hit, detail: .hr))

        draft.decreaseRBI()

        #expect(draft.rbi == 1)
    }

    @Test("本塁打以外は 0 まで下げられる")
    func otherResultsCanGoToZero() {
        var draft = PlateAppearanceDraft(batterName: "田中", rbi: 1)
        draft.select(PlateAppearanceResultOption(type: .out, detail: .k))

        draft.decreaseRBI()
        draft.decreaseRBI()

        #expect(draft.rbi == 0)
    }
}
