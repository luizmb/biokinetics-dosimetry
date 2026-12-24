import AppCore
import AppDomain
import DataStructure
import Foundation
import SwiftRex
import SwiftRexTesting
import Testing

@Suite("Reopening after the system ended the app")
@MainActor
struct AppRestorationTests {
    private let first = ModelDocument.validation
    private var gone: UUID { UUID(uuidString: "11111111-1111-1111-1111-111111111111")! }

    private func state(documents: [ModelDocument]?) -> AppState {
        var state = AppState()
        state.home.documents = documents.map { .loaded($0) } ?? .loading(previous: nil)
        state.traits = DeviceTraits(isDark: true, isCompactWidth: false, isCompactHeight: false)
        return state
    }

    private func reopened(_ screens: [SavedScreen], documents: [ModelDocument]?) -> AppState {
        var state = state(documents: documents)
        state.screensToReopen = screens
        state.reopenSavedScreens()
        return state
    }

    @Test func opensTheScreensInOrderInTheirTraits() {
        let screens = [SavedScreen(route: .editor, document: first.id), SavedScreen(route: .calculator, document: first.id)]
        let state = reopened(screens, documents: [first])
        #expect(state.routes == [.editor, .calculator])
        #expect(state.savedScreens == screens)
        #expect(state.screensToReopen.isEmpty)
        guard case .editor(let editor)? = state.path.first else { Issue.record("no editor"); return }
        #expect(editor.document == first)
        #expect(editor.traits == state.traits)
    }

    @Test func waitsForTheDocuments() {
        let screens = [SavedScreen(route: .editor, document: first.id)]
        let state = reopened(screens, documents: nil)
        #expect(state.routes.isEmpty)
        #expect(state.screensToReopen == screens)
    }

    @Test func aMissingDocumentClosesItsScreenAndWhatWasOverIt() {
        let state = reopened(
            [SavedScreen(route: .editor, document: first.id), SavedScreen(route: .calculator, document: gone), SavedScreen(route: .editor, document: first.id)],
            documents: [first]
        )
        #expect(state.routes == [.editor])
        #expect(state.screensToReopen.isEmpty)
    }

    @Test func savedScreensSurviveBeingWritten() throws {
        let screens = [SavedScreen(route: .calculator, document: first.id)]
        #expect(try JSONDecoder().decode([SavedScreen].self, from: JSONEncoder().encode(screens)) == screens)
    }
}
