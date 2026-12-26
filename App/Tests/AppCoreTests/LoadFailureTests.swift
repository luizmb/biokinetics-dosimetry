import AppCore
import AppDomain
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

    private func home(_ load: Result<[ModelDocument], PersistenceError>, from state: HomeFeature.State = .init()) -> TestStore<HomeFeature.Action, HomeFeature.State, HomeFeature.Environment> {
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
        let store = home(.success([.iodo131]), from: afterAFailure())
        store.dispatch(HomeFeature.mapAction(.alwaysFails)(.retryLoading)) { $0.loadFailure = nil }
        await store.runEffects()
        store.receive(HomeFeature.Action.prism.loadResult) { _, state in state.documents = .loaded([.iodo131]) }
        #expect(!viewState(store.state).isLoadFailed)
    }

    @Test func aModelMadeMeanwhileIsKeptAsItIsNow() async {
        var edited = ModelDocument.validation
        edited.name = "Edited since"
        let store = home(.success([.iodo131, .validation]), from: afterAFailure(having: [edited]))
        store.dispatch(.loadDocuments) { $0.loadFailure = nil }
        await store.runEffects()
        store.receive(HomeFeature.Action.prism.loadResult) { [edited] _, state in state.documents = .loaded([edited, .iodo131]) }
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

/// What the real world makes of the files it finds.
@Suite("Reading the model files")
struct ReadingDocumentsTests {
    private func load(files: [String: Data]) async throws -> Result<[ModelDocument], PersistenceError>? {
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

    private func result(of world: World) async -> Result<[ModelDocument], PersistenceError>? {
        for await result in world.loadAllDocuments().results { return result }
        return nil
    }

    private func encoded(_ document: ModelDocument) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(document)
    }

    @Test func anEmptyFolderIsAFirstLaunch() async throws {
        #expect(try await load(files: [:]) == .success([]))
    }

    @Test func filesWithNoneReadableAreAFailure() async throws {
        #expect(try await load(files: ["a.json": Data("{".utf8), "b.json": Data()]) == .failure(.decodingFailed("None of 2 files")))
    }

    @Test func oneUnreadableFileDoesNotHideTheOthers() async throws {
        let files = try ["a.json": Data("{".utf8), "b.json": encoded(.iodo131)]
        #expect(try await load(files: files)?.map { $0.map(\.id) } == .success([ModelDocument.iodo131.id]))
    }

    @Test func theFoldersOwnFailureIsTheReason() async {
        #expect(await result(of: world(.failure(.fileSystemFailed("no such folder")))) == .failure(.fileSystemFailed("no such folder")))
    }
}
