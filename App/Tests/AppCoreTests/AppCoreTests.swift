import AppCore
import AppDomain
import DataStructure
import Domain
import Foundation
import HomeFeature
import SwiftRex
import SwiftRexArchitecture
import SwiftRexTesting
import Testing

// MARK: - Behavior tests

/// Tests that exercise the HomeFeature state machine in isolation.
@Suite("HomeFeature Behavior")
@MainActor
struct HomeFeatureBehaviorTests {

    // MARK: - Helpers

    private let mockEnv = HomeModule.Environment.alwaysFails

    private func store(
        initial: HomeFeature.State = HomeFeature.initialState(with: ()),
        env: HomeFeature.Environment? = nil
    ) -> TestStore<HomeFeature.Action, HomeFeature.State, HomeFeature.Environment> {
        TestStore(
            initial: initial,
            behavior: HomeFeature.behavior(),
            environment: env ?? mockEnv
        )
    }

    // MARK: - Initial state

    @Test func initialStateIsIdle() {
        let s = HomeFeature.initialState(with: ())
        #expect(s.documents == .idle)
        #expect(s.filePicker == .idle)
    }

    // MARK: - File picker lifecycle

    @Test func openFilePickerStartsLoadingFilePicker() {
        store().dispatch(.openFilePicker) { state in
            state.filePicker = state.filePicker.startLoading()
        }
    }

    @Test func filePickerDismissedResetsFilePicker() {
        var initial = HomeFeature.initialState(with: ())
        initial.filePicker = .loading(previous: nil)
        store(initial: initial).dispatch(.filePickerDismissed) { state in
            state.filePicker = .idle
        }
    }

    // MARK: - Document management

    // .newDocument only produces .newDocumentReady (it draws the new document's id from
    // the environment) — that's what actually mutates `documents`, and it in turn
    // produces .edit. Both hops need their own runEffects()/receive(); jumping straight
    // to .edit skips the mutation entirely.

    @Test func newDocumentPrependsEmptyDocumentToLoadedList() async {
        var initial = HomeFeature.initialState(with: ())
        initial.documents = .loaded([.validation])
        let s = store(initial: initial)
        s.dispatch(.newDocument(field: .generic, name: "Untitled")) { _ in }
        await s.runEffects()
        s.receive(HomeFeature.Action.prism.newDocumentReady) { newDoc, state in
            state.isCreationSheetOpen = false
            state.documents = .loaded([newDoc, .validation])
        }
        await s.runEffects()
        s.receive(HomeFeature.Action.prism.edit) { _, _ in }
        #expect(s.state.documents.loaded?.count == 2)
        #expect(s.state.documents.loaded?.first?.name == "Untitled")
        #expect(s.state.documents.loaded?.last == .validation)
    }

    @Test func newDocumentWithoutANameIsNamedInTheInjectedLanguage() async {
        var environment = mockEnv
        environment.localized = { "<" + $0.key + ">" }
        let s = store(env: environment)
        s.dispatch(.newDocument(field: .generic, name: "  ")) { _ in }
        await s.runEffects()
        s.receive(HomeFeature.Action.prism.newDocumentReady) { newDoc, state in
            state.isCreationSheetOpen = false
            state.documents = .loaded([newDoc])
        }
        await s.runEffects()
        s.receive(HomeFeature.Action.prism.edit) { _, _ in }
        #expect(s.state.documents.loaded?.first?.name == "<Untitled>")
    }

    @Test func newDocumentFromIdleInitializesWithEmpty() async {
        let s = store()
        s.dispatch(.newDocument(field: .generic, name: "Untitled")) { _ in }
        await s.runEffects()
        s.receive(HomeFeature.Action.prism.newDocumentReady) { newDoc, state in
            state.isCreationSheetOpen = false
            state.documents = .loaded([newDoc])
        }
        await s.runEffects()
        s.receive(HomeFeature.Action.prism.edit) { _, _ in }
        #expect(s.state.documents.loaded?.count == 1)
        #expect(s.state.documents.loaded?.first?.name == "Untitled")
    }

    @Test func saveDocumentUpdatesExistingByID() async {
        var initial = HomeFeature.initialState(with: ())
        let original = ModelDocument.validation
        initial.documents = .loaded([original])
        var updated = original
        updated.name = "Validation Updated"
        let s = store(initial: initial)
        s.dispatch(.saveDocument(updated)) { state in
            state.documents = .loaded([updated])
        }
        await s.runEffects()
    }

    @Test func saveDocumentFromIdleInitializesWithDoc() async {
        let s = store()
        s.dispatch(.saveDocument(.validation)) { state in
            state.documents = .loaded([.validation])
        }
        await s.runEffects()
    }

    @Test func deleteDocumentRemovesByID() async {
        var initial = HomeFeature.initialState(with: ())
        initial.documents = .loaded([.iodo131, .validation])
        let s = store(initial: initial)
        s.dispatch(.deleteDocument(ModelDocument.validation.id)) { state in
            state.documents = .loaded([.iodo131])
        }
        await s.runEffects()
    }

    @Test func deleteDocumentNotInListIsNoOp() async {
        var initial = HomeFeature.initialState(with: ())
        initial.documents = .loaded([.iodo131])
        let s = store(initial: initial)
        let source = ActionSource(file: #file, function: #function, line: #line)
        s.dispatch(.deleteDocument(ModelDocument.validation.id), source: source)
        #expect(s.state.documents == .loaded([.iodo131]))
        await s.runEffects()
    }

    // MARK: - importXML (synchronous side effects only)

    @Test func importXMLClosesFilePickerAndStartsLoadingDocuments() async {
        var initial = HomeFeature.initialState(with: ())
        initial.filePicker = .loading(previous: nil)
        initial.documents = .loaded([.iodo131])
        let s = store(initial: initial)
        // Phase 1: synchronous state changes
        s.dispatch(.importXML(Data())) { state in
            state.filePicker = .loaded()
            state.documents = .loading(previous: [.iodo131])
        }
        // Phase 2: run the async decode effect (NeverDecodesFactory always returns failure)
        await s.runEffects()
        // Phase 3: accept the importResult(.failure) the effect dispatched
        s.receive(HomeFeature.Action.prism.importResult) { result, state in
            state.filePicker = .idle
            if case .failure(let err) = result {
                state.documents = .failed(error: err, previous: [.iodo131])
            }
        }
    }

    // MARK: - importResult

    @Test func importResultSuccessAppendsDocumentAndResetsFilePicker() async {
        var initial = HomeFeature.initialState(with: ())
        initial.documents = .loaded([.iodo131])
        initial.filePicker = .loaded()
        let doc = ModelDocument.validation
        let s = store(initial: initial)
        s.dispatch(.importResult(.success(doc))) { state in
            state.filePicker = .idle
            state.documents = .loaded([.iodo131, doc])
        }
        await s.runEffects()
    }

    @Test func importResultFailureRecordsErrorAndResetsFilePicker() {
        var initial = HomeFeature.initialState(with: ())
        initial.documents = .loaded([.iodo131])
        initial.filePicker = .loaded()
        let err = DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "bad XML"))
        store(initial: initial).dispatch(.importResult(.failure(err))) { state in
            state.filePicker = .idle
            state.documents = .failed(error: err, previous: [.iodo131])
        }
    }

    @Test func importResultSuccessFromIdleInitializesDocuments() async {
        let doc = ModelDocument.validation
        let s = store()
        s.dispatch(.importResult(.success(doc))) { state in
            state.filePicker = .idle
            state.documents = .loaded([doc])
        }
        await s.runEffects()
    }
}

// MARK: - mapState tests

@Suite("HomeFeature mapState")
@MainActor
struct HomeFeatureMapStateTests {

    @Test func cardsReflectLoadedDocuments() {
        var state = HomeFeature.initialState(with: ())
        state.documents = .loaded([.iodo131, .validation])
        let vs = HomeFeature.mapState(.alwaysFails)(state)
        #expect(vs.cards.loaded?.count == 2)
        #expect(vs.cards.loaded?[0].name == ModelDocument.iodo131.name)
        #expect(vs.cards.loaded?[1].name == ModelDocument.validation.name)
    }

    @Test func cardsIdleWhenDocumentsIdle() {
        let state = HomeFeature.initialState(with: ())
        let vs = HomeFeature.mapState(.alwaysFails)(state)
        #expect(vs.cards == .idle)
    }

    @Test func cardCompartmentAndConnectionCountsMatch() {
        var state = HomeFeature.initialState(with: ())
        state.documents = .loaded([.validation])  // 3 compartments, 3 connections
        let vs = HomeFeature.mapState(.alwaysFails)(state)
        #expect(vs.cards.loaded?[0].compartmentCount == 3)
        #expect(vs.cards.loaded?[0].connectionCount == 3)
    }

    @Test func filePickerStateForwardedToViewState() {
        var state = HomeFeature.initialState(with: ())
        state.filePicker = .loading(previous: nil)
        let vs = HomeFeature.mapState(.alwaysFails)(state)
        #expect(vs.filePicker == .loading(previous: nil))
    }
}

// MARK: - mapAction tests

/// mapAction round-trip: view actions translate to the expected domain actions.
@Suite("HomeFeature mapAction")
struct HomeFeatureMapActionTests {

    @Test func openFilePickerMapsToOpenFilePicker() {
        let action = HomeFeature.mapAction(.alwaysFails)(.openFilePicker)
        #expect(HomeFeature.Action.prism.openFilePicker.preview(action) != nil)
    }

    @Test func filePickerDismissedMapsToFilePickerDismissed() {
        let action = HomeFeature.mapAction(.alwaysFails)(.filePickerDismissed)
        #expect(HomeFeature.Action.prism.filePickerDismissed.preview(action) != nil)
    }

    @Test func newDocumentMapsToNewDocument() {
        let action = HomeFeature.mapAction(.alwaysFails)(.newDocument(field: .generic, name: "Test"))
        #expect(HomeFeature.Action.prism.newDocument.preview(action) != nil)
    }

    @Test func importXMLMapsToImportXML() {
        let data = Data("xml".utf8)
        let action = HomeFeature.mapAction(.alwaysFails)(.importXML(data))
        #expect(HomeFeature.Action.prism.importXML.preview(action) == data)
    }

    @Test func editDocumentMapsToEdit() {
        let action = HomeFeature.mapAction(.alwaysFails)(.editDocument(.validation))
        #expect(HomeFeature.Action.prism.edit.preview(action) == .validation)
    }

    @Test func calculateDocumentMapsToCalculate() {
        let action = HomeFeature.mapAction(.alwaysFails)(.calculateDocument(.iodo131))
        #expect(HomeFeature.Action.prism.calculate.preview(action) == .iodo131)
    }

    @Test func deleteDocumentMapsToDeleteDocument() {
        let id = ModelDocument.validation.id
        let action = HomeFeature.mapAction(.alwaysFails)(.deleteDocument(id))
        #expect(HomeFeature.Action.prism.deleteDocument.preview(action) == id)
    }

    @Test func saveDocumentMapsToSaveDocument() {
        let action = HomeFeature.mapAction(.alwaysFails)(.saveDocument(.validation))
        #expect(HomeFeature.Action.prism.saveDocument.preview(action) == .validation)
    }
}
