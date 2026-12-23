import AppDomain
import CalculatorFeature
import EditorFeature
import Foundation
import HomeFeature
import SwiftRex
import SwiftRexArchitecture

// MARK: - Opening where the person left off

/// A screen that was open, small enough for a system that ends the app in the background to keep for it. The
/// document itself is on disk.
public struct SavedScreen: Sendable, Equatable, Codable {
    public let route: AppRoute
    public let document: UUID

    public init(route: AppRoute, document: UUID) {
        self.route = route
        self.document = document
    }
}

public extension AppState {
    /// The screens that are open now, from the bottom.
    var savedScreens: [SavedScreen] {
        path.map { SavedScreen(route: $0.route, document: $0.document.id) }
    }

    /// Opens the screens waiting for their documents, once those are there. One whose document is gone, and what was
    /// over it, stays closed.
    mutating func reopenSavedScreens() {
        guard !screensToReopen.isEmpty, let documents = home.documents.loaded else { return }
        path += screensToReopen
            .map { screen in documents.first { $0.id == screen.document }.map { entry(for: screen.route.request($0)) } }
            .prefix { $0 != nil }
            .compactMap(\.self)
        screensToReopen = []
        applyTraitsEverywhere()
    }
}

/// Keeps the screens to open again until the documents are loaded. After Home's own behavior, which puts them in the state.
func restorationBehavior() -> Behavior<AppAction, AppState, World> {
    .reduce { action, state in
        switch action {
        case .reopen(let screens):
            state.screensToReopen = screens
            state.reopenSavedScreens()
        case .home(.loadResult):
            state.reopenSavedScreens()
        default:
            break
        }
    }
}

private extension StackEntry {
    var document: ModelDocument {
        switch self {
        case .editor(let screen): screen.document
        case .calculator(let screen): screen.document
        }
    }
}

private extension AppRoute {
    func request(_ document: ModelDocument) -> NavigationRequest {
        switch self {
        case .editor: .editor(document)
        case .calculator: .calculator(document)
        }
    }
}
