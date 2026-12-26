import AppCore
import AppDomain
import DataStructure
import Foundation
import HomeFeature
import ReactiveConcurrency
import SwiftRex
import SwiftRexTesting
import Testing

/// A model that couldn't be written: the person is told, and it's written as soon as it can be.
@Suite("Saving a model fails")
@MainActor
struct FailedSaveTests {
    /// A disk that is full until it's told otherwise.
    private final class Disk: @unchecked Sendable { // every access holds the lock
        private let lock = NSLock()
        private var full = true
        private var log: [String] = []
        var writes: [String] { lock.withLock { log } }
        func makeRoom() { lock.withLock { full = false } }
        func write(_ entry: String) -> Publisher<Void, PersistenceError> {
            .future { self.lock.withLock { () -> Result<Void, PersistenceError> in
                guard !self.full else { return .failure(.fileSystemFailed("full")) }
                self.log.append(entry)
                return .success(())
            } }
        }
    }

    private typealias Home = TestStore<HomeFeature.Action, HomeFeature.State, HomeFeature.Environment>
    private let id = ModelDocument.validation.id
    private let unsavedChanged = HomeFeature.Action.prism.unsavedChanged

    private func home(_ disk: Disk, having documents: [ModelDocument]) -> Home {
        var environment = HomeFeature.Environment.alwaysFails
        environment.saveDocument = { disk.write("save \($0.name)") }
        environment.deleteDocument = { _ in disk.write("delete") }
        var state = HomeFeature.State()
        state.documents = .loaded(documents)
        return TestStore(initial: state, behavior: HomeFeature.behavior(), environment: environment)
    }

    private func isSaveFailed(_ store: Home) -> Bool { HomeFeature.mapState(.alwaysFails)(store.state).isSaveFailed }

    /// Runs the effects until Home hears from the disk: writes wait for each other on their own time, which the
    /// store doesn't.
    private func runWrites(_ store: Home) async {
        for _ in 0 ..< 400 where store.receivedActions.isEmpty {
            await store.runEffects()
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
    }

    @Test func theScreenSaysSoUntilItIsSaved() async {
        let disk = Disk()
        var edited = ModelDocument.validation
        edited.name = "Edited"
        let store = home(disk, having: [.validation])
        store.dispatch(.saveDocument(edited)) { [edited] in $0.documents = .loaded([edited]) }
        await runWrites(store)
        store.receive(unsavedChanged) { [id] ids, state in #expect(ids == [id]); state.unsaved = [id] }
        #expect(isSaveFailed(store))

        disk.makeRoom()
        store.dispatch(HomeFeature.mapAction(.alwaysFails)(.retrySaving)) { _ in }
        await runWrites(store)
        store.receive(unsavedChanged) { _, state in state.unsaved = [] }
        #expect(!isSaveFailed(store))
        #expect(disk.writes == ["save Edited"])
    }

    @Test func aDeletionThatFailedIsTriedAgainAsOne() async {
        let disk = Disk()
        let store = home(disk, having: [.validation])
        store.dispatch(.deleteDocument(id)) { $0.documents = .loaded([]) }
        await runWrites(store)
        store.receive(unsavedChanged) { [id] _, state in state.unsaved = [id] }

        disk.makeRoom()
        store.dispatch(.retrySaving) { _ in }
        await runWrites(store)
        store.receive(unsavedChanged) { _, state in state.unsaved = [] }
        #expect(disk.writes == ["delete"])
    }
}

/// What a copy, or a file, brings.
@Suite("A model from another")
@MainActor
struct CopiedDocumentTests {
    private let newId = UUID(uuid: (9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9))

    private func home() -> TestStore<HomeFeature.Action, HomeFeature.State, HomeFeature.Environment> {
        var environment = HomeFeature.Environment.alwaysFails
        environment.newId = { [newId] in newId }
        environment.jsonDecoder = JSONDecoder()
        var state = HomeFeature.State()
        state.documents = .loaded([.validation])
        return TestStore(initial: state, behavior: HomeFeature.behavior(), environment: environment)
    }

    /// With the file's own id it would be written over the model that has it here.
    @Test func anImportedModelIsOneOfItsOwn() async throws {
        let data = try JSONEncoder().encode(ModelDocument.validation)
        let store = home()
        store.dispatch(.importJSON(data)) { state in
            state.filePicker = .loaded()
            state.documents = .loading(previous: [.validation])
        }
        await store.runEffects()
        store.receive(HomeFeature.Action.prism.importResult) { [newId] _, state in
            state.filePicker = .idle
            state.documents = .loaded([.validation, ModelDocument.validation.copied(as: newId)])
        }
        await store.runEffects()
    }

    @Test func aCopyDiffersOnlyInIdAndName() {
        var original = ModelDocument.validation
        original.backdrop = EditorBackdrop.allCases.last
        var expected = original
        expected.id = newId
        expected.name = "Copy"
        #expect(original.copied(as: newId, named: "Copy") == expected)
        #expect(original.backdrop != nil)
    }
}
