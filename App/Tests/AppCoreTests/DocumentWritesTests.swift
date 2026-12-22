import AppDomain
import Foundation
import HomeFeature
import ReactiveConcurrency
import SwiftRex
import Testing

/// Documents are written one at a time, in the order they were asked for, whatever each write takes.
@Suite("Document writes")
@MainActor
struct DocumentWritesTests {
    /// A disk that takes longer over the first write than over the next ones.
    private final class SlowDisk: @unchecked Sendable { // every access holds the lock
        private let lock = NSLock()
        private var started = 0
        private var log: [String] = []
        private var files: [UUID: String] = [:]
        var writes: [String] { lock.withLock { log } }
        var stored: [UUID: String] { lock.withLock { files } }

        func run(_ entry: String, _ change: @escaping @Sendable (inout [UUID: String]) -> Void, failing: Bool = false) -> Publisher<Void, PersistenceError> {
            .future {
                let order = self.lock.withLock { () -> Int in self.started += 1; return self.started }
                try? await Task.sleep(nanoseconds: order == 1 ? 60_000_000 : 1_000_000)
                return self.lock.withLock {
                    self.log.append(entry)
                    guard !failing else { return .failure(.fileSystemFailed("full")) }
                    change(&self.files)
                    return .success(())
                }
            }
        }
    }

    private func store(_ disk: SlowDisk, failing: String? = nil) -> Store<HomeFeature.Action, HomeFeature.State, HomeFeature.Environment> {
        var environment = HomeFeature.Environment.alwaysFails
        environment.saveDocument = { doc in disk.run("save \(doc.name)", { $0[doc.id] = doc.name }, failing: doc.name == failing) }
        environment.deleteDocument = { id in disk.run("delete", { $0[id] = nil }) }
        return Store(initial: HomeFeature.initialState(with: ()), behavior: HomeFeature.behavior(), environment: environment)
    }

    private func named(_ name: String) -> ModelDocument {
        var document = ModelDocument.validation
        document.name = name
        return document
    }

    private func wait(for count: Int, on disk: SlowDisk) async {
        for _ in 0 ..< 400 where disk.writes.count < count { try? await Task.sleep(nanoseconds: 5_000_000) }
    }

    @Test func theLastSaveIsTheOneThatStays() async {
        let disk = SlowDisk()
        let store = store(disk)
        ["one", "two", "three"].forEach { store.dispatch(.saveDocument(named($0))) }
        await wait(for: 3, on: disk)
        #expect(disk.writes == ["save one", "save two", "save three"])
        #expect(disk.stored == [ModelDocument.validation.id: "three"])
    }

    @Test func aDocumentDeletedRightAfterASaveStaysDeleted() async {
        let disk = SlowDisk()
        let store = store(disk)
        store.dispatch(.saveDocument(named("one")))
        store.dispatch(.deleteDocument(ModelDocument.validation.id))
        await wait(for: 2, on: disk)
        #expect(disk.writes == ["save one", "delete"])
        #expect(disk.stored.isEmpty)
    }

    @Test func aFailedWriteDoesNotStopTheNext() async {
        let disk = SlowDisk()
        let store = store(disk, failing: "one")
        store.dispatch(.saveDocument(named("one")))
        store.dispatch(.saveDocument(named("two")))
        await wait(for: 2, on: disk)
        #expect(disk.stored == [ModelDocument.validation.id: "two"])
    }
}
