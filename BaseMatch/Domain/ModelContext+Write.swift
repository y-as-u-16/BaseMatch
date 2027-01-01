import Foundation
import SwiftData

extension ModelContext {
    /// 変更をまとめて1回だけ保存する。途中か保存で失敗したら、すべて操作前に戻す。
    /// 入れ子にすると内側だけが先に保存されるため、`changes` の中では呼ばない。
    func saveOrRollback<Result>(_ changes: () throws -> Result) throws -> Result {
        do {
            let result = try changes()
            try save()
            return result
        } catch {
            rollback()
            discardStaleFetchResult()
            throw error
        }
    }

    /// `delete(model:where:)` は保存を待たずにストアへ書き込み、rollback で戻せない。
    /// 失敗時に元へ戻せるよう、1件ずつ削除の予約だけをする。
    func deleteOnSave<Model: PersistentModel>(
        _ model: Model.Type,
        where predicate: Predicate<Model>
    ) throws {
        for record in try fetch(FetchDescriptor(predicate: predicate)) {
            delete(record)
        }
    }

    /// iOS 26.5 では rollback 直後の最初の fetch が巻き戻し前の値を返す（27 では起きない）。
    /// どの型を読んでも解消するため、件数の少ない MyTeam を空読みする。CI は 27 だけなので、手元の 26.5 で確かめる。
    private func discardStaleFetchResult() {
        var descriptor = FetchDescriptor<MyTeam>()
        descriptor.fetchLimit = 1
        _ = try? fetch(descriptor)
    }
}
