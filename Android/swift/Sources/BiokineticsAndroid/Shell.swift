import AppCore
import AppDomain
import SwiftRexArchitecture

/// What the app's frame needs: which screens are open, and how to draw them.
public struct ShellState: Sendable, Equatable {
    /// "editor" or "calculator" for each open screen, over Home, which is always there.
    public let screens: [String]
    public let isDark: Bool

    init(_ state: AppState) {
        screens = state.routes.map(\.rawValue)
        isDark = state.traits.isDark
    }
}

public enum ShellAction: Sendable {
    /// Android's Back: leaves the top screen.
    case back

    var action: AppAction {
        switch self {
        case .back: .navigation(.pop)
        }
    }
}
