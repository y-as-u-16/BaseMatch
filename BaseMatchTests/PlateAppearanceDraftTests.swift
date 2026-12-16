import Testing

@testable import BaseMatch

@Suite("打席入力の下書き")
struct PlateAppearanceDraftTests {
    @Test("次の打席へはイニングだけを引き継ぐ")
    func nextKeepsOnlyInning() {
        let draft = PlateAppearanceDraft(
            batterName: "田中",
            inning: 4,
            rbi: 2,
            selected: PlateAppearanceResultOption(type: .hit, detail: .double)
        )

        let next = draft.next()

        #expect(next.inning == 4)
        #expect(next.batterName.isEmpty)
        #expect(next.rbi == 0)
        #expect(next.selected == nil)
    }
}
