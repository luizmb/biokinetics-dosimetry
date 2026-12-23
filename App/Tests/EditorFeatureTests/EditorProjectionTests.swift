import AppDomain
import Domain
import EditorFeature
import Foundation
import SwiftRex
import SwiftRexArchitecture
import Testing

/// A finger on the canvas moves the canvas and nothing else: the panels' view state, with every
/// number in the model written out, is not made again until something the panels show changes.
@Suite("Editor projections")
@MainActor
struct EditorProjectionTests {
    private typealias Point = EditorFeature.CanvasPoint

    @MainActor
    private final class Emissions<Value: Sendable> {
        private(set) var values: [Value] = []
        private var token: UISubscriptionToken?

        init(_ store: some StoreType<EditorFeature.ViewAction, Value>) {
            token = store.stateStream.subscribe { value in MainActor.assumeIsolated { self.values.append(value) } }.1
        }
    }

    private static func touches(_ points: [Int: Point]) -> EditorFeature.CanvasTouches {
        .init(touches: points, viewCenter: Point(x: 200, y: 400))
    }

    private static let gestures: [EditorFeature.Action] = [
        // A pan
        .canvasTouchesChanged(touches([1: Point(x: 100, y: 100)])),
        .canvasTouchesChanged(touches([1: Point(x: 140, y: 90)])),
        .canvasTouchesEnded,
        // A pinch
        .canvasTouchesChanged(touches([1: Point(x: 150, y: 400), 2: Point(x: 250, y: 400)])),
        .canvasTouchesChanged(touches([1: Point(x: 100, y: 420), 2: Point(x: 300, y: 420)])),
        .canvasTouchesEnded,
        // A drag
        .beginCompartmentDrag(id: "A", x: 0, y: 0),
        .moveCompartment(id: "A", x: 12, y: 34),
        .endCompartmentDrag,
        // A double tap
        .setCanvasTransform(offsetX: 0, offsetY: 0, scale: 1),
    ]

    private func editor() -> Store<EditorFeature.Action, EditorFeature.State, EditorFeature.Environment> {
        Store(initial: EditorFeature.State(document: .validation), behavior: EditorFeature.behavior(), environment: .test)
    }

    @Test func canvasGesturesNeverRemakeThePanels() {
        let store = editor()
        let panels = Emissions(EditorFeature.panels(store, .test))
        let canvas = Emissions(EditorFeature.canvas(store, .test))

        Self.gestures.forEach { store.dispatch($0) }

        #expect(panels.values.isEmpty)
        #expect(canvas.values.count == Self.gestures.count)
        #expect(canvas.values.last?.nodes.first { $0.id == "A" }?.box.center == Point(x: 12, y: 34))
    }

    @Test func whatThePanelsShowStillReachesThem() {
        let store = editor()
        let panels = Emissions(EditorFeature.panels(store, .test))

        store.dispatch(EditorFeature.Action.moveCompartment(id: "A", x: 12, y: 34))
        store.dispatch(EditorFeature.Action.selectCompartment("A"))
        store.dispatch(EditorFeature.Action.updateCompartmentName(id: "A", name: "Blood"))
        store.dispatch(EditorFeature.Action.updateCompartmentTint(id: "A", tint: .steel))

        #expect(panels.values.first?.selectedCompartmentId == "A")
        #expect(panels.values.last?.compartments.first { $0.id == "A" }?.name == "Blood")
        #expect(panels.values.last?.links.first?.fromName == "Blood")
        #expect(panels.values.last?.compartments.first { $0.id == "A" }?.tint == .steel)
    }

    @Test func anArrowFollowsBothItsCompartments() {
        let store = editor()
        let canvas = Emissions(EditorFeature.canvas(store, .test))

        store.dispatch(EditorFeature.Action.moveCompartment(id: "B", x: 7, y: 9))

        // A→B, B→C, C→B
        #expect(canvas.values.last?.links.map { $0.to.center == Point(x: 7, y: 9) } == [true, false, true])
        #expect(canvas.values.last?.links.map { $0.from.center == Point(x: 7, y: 9) } == [false, true, false])
    }
}
