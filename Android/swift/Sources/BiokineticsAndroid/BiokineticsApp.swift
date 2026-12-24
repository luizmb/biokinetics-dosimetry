import AppCore
import AppDomain
import CalculatorFeature
import EditorFeature
import Foundation
import HomeFeature
import Localization
import ReactiveConcurrency
import SwiftRex
import SwiftRexAndroid
import SwiftRexArchitecture

/// The app's one store, for Kotlin: it makes it at launch, keeps it while the process lives, and makes each screen's
/// `ViewStore` from the handles below. Everything here is called on the main thread.
public final class BiokineticsApp: Sendable {
    private let live: LiveApp

    /// - Parameters:
    ///   - documents: The folder the app keeps its files in.
    ///   - language: The person's locale, as a BCP 47 tag.
    ///   - texts: The texts file (`texts.json`).
    ///   - screen: What the screen is like at launch.
    ///   - traits: What it becomes, a `KotlinSource` of ``ScreenTraits`` by its handle.
    public init(documents: String, language: String, texts: [UInt8], screen: ScreenTraits, traits: Int64) {
        live = MainActor.assumeIsolated {
            LiveApp(world: world(documents: documents, language: language, texts: texts, traits: traits), initial: AppState(traits: screen.traits))
        }
    }

    private init(_ live: LiveApp) {
        self.live = live
    }

    /// The same app in another language: a new store that carries on from this one's state.
    public func speaking(_ language: String, documents: String, texts: [UInt8], traits: Int64) -> BiokineticsApp {
        BiokineticsApp(
            MainActor.assumeIsolated {
                live.save()
                return live.handedOver(to: world(documents: documents, language: language, texts: texts, traits: traits))
            }
        )
    }

    /// Writes now what the editor is waiting to save: the app is leaving the screen.
    public func save() {
        MainActor.assumeIsolated { live.save() }
    }

    /// The open screens, for Android to keep while the app is in the background; "" when there are none.
    public func openScreens() -> String {
        MainActor.assumeIsolated { live.openScreens }
    }

    /// Opens what ``openScreens()`` said, after Android ended the app.
    public func reopen(_ screens: String) {
        MainActor.assumeIsolated { live.reopen(screens) }
    }

    // MARK: - Stores, each for one `ViewStore`

    public func shellStore() -> Int64 { MainActor.assumeIsolated { live.shell().address() } }
    public func homeStore() -> Int64 { MainActor.assumeIsolated { live.home().address() } }
    public func calculatorStore() -> Int64 { MainActor.assumeIsolated { live.calculator().address() } }
    public func editorStore() -> Int64 { MainActor.assumeIsolated { live.editor().address() } }
    public func canvasStore() -> Int64 { MainActor.assumeIsolated { live.canvas().address() } }
}

/// What the screen is like, from Android's configuration.
public struct ScreenTraits: Sendable {
    let traits: DeviceTraits

    public init(isDark: Bool, isCompactWidth: Bool, isCompactHeight: Bool) {
        traits = DeviceTraits(isDark: isDark, isCompactWidth: isCompactWidth, isCompactHeight: isCompactHeight)
    }
}

// MARK: - The boundary

@MainActor
private func world(documents: String, language: String, texts: [UInt8], traits: Int64) -> World {
    let locale = Locale(identifier: language)
    let screen = KotlinPublisher<ScreenTraits>(handle: traits)
    return .real(
        deviceTraits: { screen.publisher.map(\.traits).catch { _ in Publisher<DeviceTraits, Never>.empty() } },
        locale: locale,
        // Without its file the app still reads: each text's key is its English.
        localized: ((try? JSONDecoder().decode(Texts.self, from: Data(texts))) ?? Texts(source: "en", texts: [:])).phrase(in: locale),
        documents: { .success(URL(fileURLWithPath: documents, isDirectory: true)) }
    )
}

/// The store, and the last state it reported: a store can only be followed, and Android asks for things at once.
@MainActor
private final class LiveApp {
    private let world: World
    private let store: MainStoreType
    private var state: AppState
    private var token: UISubscriptionToken?

    init(world: World, initial: AppState) {
        self.world = world
        state = initial
        store = MainStore.app(world: world, initial: initial)
        token = store.stateStream.observe { [weak self] in self?.state = $0 }
    }

    func save() {
        store.dispatch(.autosaveEditor)
    }

    /// A calculation belongs to the store that started it, so the new one starts it again.
    func handedOver(to world: World) -> LiveApp {
        let next = LiveApp(world: world, initial: state)
        if case .calculator(let screen)? = state.path.last, screen.isCalculating { next.store.dispatch(.calculator(.calculate)) }
        return next
    }

    var openScreens: String {
        state.path.isEmpty ? "" : (try? JSONEncoder().encode(state.savedScreens)).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }

    func reopen(_ screens: String) {
        guard let screens = try? JSONDecoder().decode([SavedScreen].self, from: Data(screens.utf8)) else { return }
        store.dispatch(.reopen(screens))
    }

    func shell() -> StoreHandle {
        StoreHandle(store.projection(action: { (action: ShellAction) in action.action }, state: ShellState.init))
    }

    func home() -> StoreHandle {
        let environment = AppScopes.home.environment.narrow(world)
        let localized = world.localized
        return StoreHandle(
            store
                .projection(action: { (action: HomeFeature.Action) in .home(action) }, state: \.home)
                .featureProjection(environment: environment, action: HomeFeature.mapAction, state: HomeFeature.mapState)
                .projection(action: { (action: HomeAction) in action.action }, state: { HomeState(state: $0, localized: localized) })
        )
    }

    func calculator() -> StoreHandle {
        let environment = AppScopes.calculator.environment.narrow(world)
        let localized = world.localized
        let state = CalculatorFeature.mapState.run(environment), action = CalculatorFeature.mapAction.run(environment)
        return StoreHandle(
            leaving: store
                .projection(action: { (action: CalculatorFeature.Action) in .calculator(action) }, state: { AppScopes.calculator.state.preview($0) })
                .buffer()
                .projection(action: { (view: CalculatorAction) in action(view.action) }, state: { $0.map { CalculatorState(state: state($0), localized: localized) } })
        )
    }

    /// The panels: buffered without what a finger moves, as on iOS.
    func editor() -> StoreHandle {
        let environment = AppScopes.editor.environment.narrow(world)
        let localized = world.localized
        let state = EditorFeature.mapState.run(environment), action = EditorFeature.mapAction.run(environment)
        return StoreHandle(
            leaving: store
                .projection(action: { (action: EditorFeature.Action) in .editor(action) }, state: { AppScopes.editor.state.preview($0)?.withoutPlacement })
                .buffer()
                .projection(action: { (view: EditorAction) in action(view.action) }, state: { $0.map { EditorState(state: state($0), localized: localized) } })
        )
    }

    func canvas() -> StoreHandle {
        let environment = AppScopes.editor.environment.narrow(world)
        let state = EditorFeature.mapCanvas.run(environment), action = EditorFeature.mapAction.run(environment)
        return StoreHandle(
            leaving: store
                .projection(action: { (action: EditorFeature.Action) in .editor(action) }, state: { AppScopes.editor.state.preview($0) })
                .buffer()
                .projection(action: { (view: CanvasAction) in action(view.action) }, state: { $0.map { CanvasState(state: state($0)) } })
        )
    }
}
