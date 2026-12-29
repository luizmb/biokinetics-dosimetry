import AppDomain
import Foundation
import HomeFeature
import Testing

extension SnapshotTests {
    @Suite("Home") @MainActor
    struct Home {

        private let env = HomeModule.Environment.alwaysFails

        @Test func snapshotIdleState() async throws {
            let feature = TestFeature<HomeFeature>(initial: HomeFeature.initialState(with: ()), environment: env)
            try await snap(feature, named: "home-idle")
        }

        @Test func snapshotLoadedDocuments() async throws {
            var initial = HomeFeature.initialState(with: ())
            initial.documents = .loaded([.iodo131, .validation])
            let feature = TestFeature<HomeFeature>(initial: initial, environment: env)
            try await snap(feature, named: "home-loaded")
        }

        @Test func snapshotEmptyDocumentList() async throws {
            var initial = HomeFeature.initialState(with: ())
            initial.documents = .loaded([])
            let feature = TestFeature<HomeFeature>(initial: initial, environment: env)
            try await snap(feature, named: "home-empty")
        }

        @Test func snapshotFilePickerOpen() async throws {
            var initial = HomeFeature.initialState(with: ())
            initial.documents = .loaded([.iodo131])
            initial.filePicker = .loading(previous: nil)
            let feature = TestFeature<HomeFeature>(initial: initial, environment: env)
            try await snap(feature, named: "home-file-picker-open")
        }

        @Test func snapshotImportFailed() async throws {
            let err = DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "XML schema not supported"))
            var initial = HomeFeature.initialState(with: ())
            initial.documents = .failed(error: err, previous: [.iodo131])
            let feature = TestFeature<HomeFeature>(initial: initial, environment: env)
            try await snap(feature, named: "home-import-error")
        }

        @Test func snapshotLoadFailed() async throws {
            var initial = HomeFeature.initialState(with: ())
            initial.loadFailure = .fileSystemFailed("")
            let feature = TestFeature<HomeFeature>(initial: initial, environment: env)
            try await snap(feature, named: "home-load-failed")
        }

        @Test func snapshotSaveFailed() async throws {
            var initial = HomeFeature.initialState(with: ())
            initial.documents = .loaded([.iodo131])
            initial.unsaved = [ModelDocument.iodo131.id]
            let feature = TestFeature<HomeFeature>(initial: initial, environment: env)
            try await snap(feature, named: "home-save-failed")
        }

        @Test func snapshotUnreadable() async throws {
            var initial = HomeFeature.initialState(with: ())
            initial.documents = .loaded([.iodo131])
            initial.unreadable = ["a", "b"]
            let feature = TestFeature<HomeFeature>(initial: initial, environment: env)
            try await snap(feature, named: "home-unreadable")
        }

        @Test func snapshotLoadingDocuments() async throws {
            var initial = HomeFeature.initialState(with: ())
            initial.documents = .loading(previous: [.iodo131])
            let feature = TestFeature<HomeFeature>(initial: initial, environment: env)
            try await snap(feature, named: "home-loading")
        }
    }
}
