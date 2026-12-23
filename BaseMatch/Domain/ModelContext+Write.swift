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

    /// rollback 直後の最初の fetch は、対象の型によらず巻き戻し前の値を返す（iOS 26.5 で確認）。
    /// 元の失敗を伝えることを優先し、ここでの失敗は無視する。
    private func discardStaleFetchResult() {
        var descriptor = FetchDescriptor<MyTeam>()
        descriptor.fetchLimit = 1
        _ = try? fetch(descriptor)
    }
}
