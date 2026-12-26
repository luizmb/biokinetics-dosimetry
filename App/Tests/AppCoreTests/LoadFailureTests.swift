import AppCore
import AppDomain
import FP
import Foundation
import HomeFeature
import ReactiveConcurrency
import SwiftRex
import SwiftRexTesting
import Testing

/// Saved models that can't be read: the person is told, can try again, and nothing they have is written over.
@Suite("Loading the saved models fails")
@MainActor
struct LoadFailureTests {
    private let failure = PersistenceError.fileSystemFailed("no such folder")

    private func home(_ load: Result<StoredDocuments, PersistenceError>, from state: HomeFeature.State = .init()) -> TestStore<HomeFeature.Action, HomeFeature.State, HomeFeature.Environment> {
        var environment = HomeFeature.Environment.alwaysFails
        environment.loadAllDocuments = { .future { load } }
        return TestStore(initial: state, behavior: HomeFeature.behavior(), environment: environment)
    }

    private func afterAFailure(having documents: [ModelDocument]? = nil) -> HomeFeature.State {
        var state = HomeFeature.State()
        state.loadFailure = failure
        documents.map { state.documents = .loaded($0) }
        return state
    }

    private func viewState(_ state: HomeFeature.State) -> HomeFeature.ViewState {
        HomeFeature.mapState(.alwaysFails)(state)
    }

    @Test func theScreenSaysSo() async {
        let store = home(.failure(failure))
        store.dispatch(.loadDocuments) { _ in }
        await store.runEffects()
        store.receive(HomeFeature.Action.prism.loadResult) { [failure] _, state in state.loadFailure = failure }
        #expect(viewState(store.state).isLoadFailed)
        #expect(!viewState(HomeFeature.State()).isLoadFailed)
    }

    @Test func tryingAgainLoadsThem() async {
        let store = home(.success(StoredDocuments(documents: [.iodo131])), from: afterAFailure())
        store.dispatch(HomeFeature.mapAction(.alwaysFails)(.retryLoading)) { _ in }
        await store.runEffects()
        store.receive(HomeFeature.Action.prism.loadResult) { _, state in state.documents = .loaded([.iodo131]); state.loadFailure = nil }
        #expect(!viewState(store.state).isLoadFailed)
    }

    @Test func aModelMadeMeanwhileIsKeptAsItIsNow() async {
        var edited = ModelDocument.validation
        edited.name = "Edited since"
        let store = home(.success(StoredDocuments(documents: [.iodo131, .validation])), from: afterAFailure(having: [edited]))
        store.dispatch(.loadDocuments) { _ in }
        await store.runEffects()
        store.receive(HomeFeature.Action.prism.loadResult) { [edited] _, state in state.documents = .loaded([edited, .iodo131]); state.loadFailure = nil }
    }

    /// Unread, every sample looks deleted: restoring would write the originals over edited ones.
    @Test func samplesCannotBeRestoredMeanwhile() async {
        let state = afterAFailure(having: [.validation])
        #expect(viewState(state).restorableSampleCount == 0)
        let store = home(.failure(failure), from: state)
        store.dispatch(.restoreSampleModels) { _ in }
        await store.runEffects()
    }
}

/// Some files read, some not: the person is told how many weren't.
@Suite("Some saved models can't be read")
@MainActor
struct UnreadableDocumentsTests {
    private let environment = HomeFeature.Environment.alwaysFails

    private func home(_ state: HomeFeature.State, _ load: StoredDocuments = StoredDocuments(documents: [])) -> TestStore<HomeFeature.Action, HomeFeature.State, HomeFeature.Environment> {
        var environment = environment
        environment.loadAllDocuments = { .just(load) }
        return TestStore(initial: state, behavior: HomeFeature.behavior(), environment: environment)
    }

    @Test func theScreenSaysHowMany() async {
        let store = home(.init(), StoredDocuments(documents: [.iodo131], unreadable: ["a", "b"]))
        store.dispatch(.loadDocuments) { _ in }
        await store.runEffects()
        store.receive(HomeFeature.Action.prism.loadResult) { _, state in
            state.documents = .loaded([.iodo131])
            state.unreadable = ["a", "b"]
        }
        #expect(HomeFeature.mapState(environment)(store.state).unreadableCount == 2)
    }
}

/// The list while an import runs, and after one that failed.
@Suite("The models held during an import")
@MainActor
struct HeldDocumentsTests {
    nonisolated static let error = DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "broken"))
    nonisolated static let held: [ModelDocument] = [.iodo131, .validation]
    nonisolated static let statuses: [@Sendable ([ModelDocument]) -> Loading<[ModelDocument], DecodingError>] = [
        { .loading(previous: $0) },
        { .failed(error: error, previous: $0) }
    ]

    private func home(_ documents: Loading<[ModelDocument], DecodingError>) -> TestStore<HomeFeature.Action, HomeFeature.State, HomeFeature.Environment> {
        var state = HomeFeature.State()
        state.documents = documents
        return TestStore(initial: state, behavior: HomeFeature.behavior(), environment: .alwaysFails)
    }

    @Test(arguments: statuses.indices) func savingOneKeepsTheOthers(_ index: Int) async {
        let status = Self.statuses[index]
        var edited = ModelDocument.validation
        edited.name = "Edited"
        let store = home(status(Self.held))
        store.dispatch(.saveDocument(edited)) { [edited] in $0.documents = status([.iodo131, edited]) }
        await store.runEffects()
    }

    @Test(arguments: statuses.indices) func savingANewOneKeepsTheOthers(_ index: Int) async {
        let store = home(Self.statuses[index]([.iodo131]))
        store.dispatch(.saveDocument(.validation)) { $0.documents = .loaded(Self.held) }
        await store.runEffects()
    }

    @Test(arguments: statuses.indices) func oneCanBeDeleted(_ index: Int) async {
        let status = Self.statuses[index]
        let store = home(status(Self.held))
        store.dispatch(.deleteDocument(ModelDocument.validation.id)) { $0.documents = status([.iodo131]) }
        await store.runEffects()
    }
}

/// What the real world makes of the files it finds.
@Suite("Reading the model files")
struct ReadingDocumentsTests {
    private func load(files: [String: Data]) async throws -> Result<StoredDocuments, PersistenceError>? {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let folder = root.appendingPathComponent("Biokinetics", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try files.forEach { try $0.value.write(to: folder.appendingPathComponent($0.key)) }
        return await result(of: world(.success(root)))
    }

    private func world(_ documents: Result<URL, PersistenceError>) -> World {
        .real(deviceTraits: { .empty() }, locale: Locale(identifier: "en"), localized: { "\($0)" }, documents: { documents })
    }

    private func result(of world: World) async -> Result<StoredDocuments, PersistenceError>? {
        for await result in world.loadAllDocuments().results { return result }
        return nil
    }

    private func encoded(_ document: ModelDocument) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(document)
    }

    @Test func anEmptyFolderIsAFirstLaunch() async throws {
        #expect(try await load(files: [:]) == .success(StoredDocuments(documents: [])))
    }

    @Test func filesWithNoneReadableAreAFailure() async throws {
        #expect(try await load(files: ["a.json": Data("{".utf8), "b.json": Data()]) == .failure(.decodingFailed("None of 2 files")))
    }

    @Test func oneUnreadableFileDoesNotHideTheOthers() async throws {
        let files = try ["a.json": Data("{".utf8), "b.json": encoded(.iodo131)]
        let stored = try await load(files: files)?.success
        #expect(stored?.documents.map(\.id) == [ModelDocument.iodo131.id])
        #expect(stored?.unreadable == ["a"])
    }

    @Test func theFoldersOwnFailureIsTheReason() async {
        #expect(await result(of: world(.failure(.fileSystemFailed("no such folder")))) == .failure(.fileSystemFailed("no such folder")))
    }
}
