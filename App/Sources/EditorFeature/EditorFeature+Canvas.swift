import AppDomain
import Domain
import Localization
import SwiftRex
import SwiftRexArchitecture
import SwiftUI

// MARK: - Two projections of one store

/// A finger on the canvas changes the state on every move. The canvas follows it; the panels (every
/// name, rate and half-life written out) must not, so each has its own projection.
extension EditorFeature {
    /// What the panels, the toolbar and the shell show. Panning, zooming and dragging never reach
    /// `mapState`: the state is stripped of where things are drawn, and the buffer drops it when
    /// nothing else changed.
    @MainActor
    public static func panels(
        _ store: any StoreType<Action, State>,
        _ environment: Environment
    ) -> StoreProjection<ViewAction, ViewState> {
        store
            .projection(action: { (action: Action) in action }, state: \.withoutPlacement)
            .buffer()
            .projection(environment: environment, action: mapAction, state: mapState)
    }

    /// What the canvas draws.
    @MainActor
    public static func canvas(
        _ store: any StoreType<Action, State>,
        _ environment: Environment
    ) -> StoreProjection<ViewAction, CanvasState> {
        store.featureProjection(environment: environment, action: mapAction, state: mapCanvas)
    }
}

extension EditorFeature.State {
    /// This state without where anything is drawn: no pan, zoom or drag, and every compartment at
    /// the origin. Two states that differ only by a canvas gesture are equal here.
    var withoutPlacement: Self {
        var state = self
        state.canvasOffset = EditorFeature.CanvasPoint(x: 0, y: 0)
        state.canvasScale = 1
        state.canvasTouchSession = nil
        state.canvasPinchPreview = nil
        state.compartmentDragOrigin = nil
        state.document.visuals = document.visuals.mapValues { CompartmentVisuals(x: 0, y: 0, tint: $0.tint) }
        return state
    }
}

// MARK: - Canvas state

extension EditorFeature {
    /// Where a compartment is drawn, in canvas units: its centre and its size.
    public struct CanvasBox: Sendable, Equatable {
        public var center: CanvasPoint
        public var width: Double
        public var height: Double
    }

    public struct CanvasNode: Identifiable, Sendable, Equatable {
        public var id: String
        public var name: String
        public var tint: CompartmentTint
        public var box: CanvasBox
        public var isSelected: Bool
        public var follow: Bool
        public var intake: Bool
        public var dispose: Bool
        /// The fraction taken in, as its arrow shows it; `nil` when there is none to show.
        public var intakeText: String?
    }

    /// A transfer, with both ends already looked up.
    public struct CanvasLink: Identifiable, Sendable, Equatable {
        public var id: Int
        public var from: CanvasBox
        public var to: CanvasBox
        public var fromTint: CompartmentTint
        public var isSelected: Bool
    }

    /// Made again on every finger move, so it holds only what the canvas draws.
    public struct CanvasState: Sendable, Equatable {
        public var nodes: [CanvasNode]
        public var links: [CanvasLink]
        /// Draws the graph paper, sliding with the canvas; otherwise the backdrop behind shows.
        public var drawsGraphPaper: Bool
        public var showKValues: Bool
        public var offset: CanvasPoint
        public var scale: Double
        /// A pinch in progress, relative to the committed layout: scale it by `pinchScale` about
        /// the view's centre, then move it by `pinchOffset`. Identity between pinches.
        public var pinchScale: Double
        public var pinchOffset: CanvasPoint
        /// Non-nil while a compartment is dragged: which, and where it stood when the drag began.
        public var dragOrigin: CompartmentDragOrigin?
        public var colorScheme: ColorScheme
    }

    public static let mapCanvas = Reader<Environment, @MainActor @Sendable (State) -> CanvasState> { env in { state in
        let model = state.currentModel
        let visuals = state.document.visuals
        let sizes = compartmentNodeSizes(of: model)
        let box = { (id: String) -> CanvasBox in
            CanvasBox(
                center: CanvasPoint(x: visuals[id]?.x ?? 450, y: visuals[id]?.y ?? 310),
                width: sizes[id]?.width ?? 84,
                height: sizes[id]?.height ?? 48
            )
        }
        return CanvasState(
            nodes: model.compartments.map { compartment in
                CanvasNode(
                    id: compartment.id,
                    name: compartment.name,
                    tint: visuals[compartment.id]?.tint ?? .steel,
                    box: box(compartment.id),
                    isSelected: state.selectedCompartmentId == compartment.id,
                    follow: compartment.follow,
                    intake: compartment.intake,
                    dispose: compartment.dispose,
                    intakeText: compartment.intake && compartment.fraction > 0 ? env.formatDouble(compartment.fraction, 2) : nil
                )
            },
            links: model.connections.enumerated().map { index, connection in
                CanvasLink(
                    id: index,
                    from: box(connection.from),
                    to: box(connection.to),
                    fromTint: visuals[connection.from]?.tint ?? .steel,
                    isSelected: state.selectedLinkIndex == index
                )
            },
            drawsGraphPaper: state.document.resolvedBackdrop == .graphPaper,
            showKValues: state.showKValues,
            offset: state.canvasOffset,
            scale: state.canvasScale,
            pinchScale: state.canvasPinchPreview.map { $0.scale / state.canvasScale } ?? 1,
            pinchOffset: state.canvasPinchPreview.map {
                CanvasPoint(
                    x: $0.offset.x - state.canvasOffset.x * $0.scale / state.canvasScale,
                    y: $0.offset.y - state.canvasOffset.y * $0.scale / state.canvasScale
                )
            } ?? CanvasPoint(x: 0, y: 0),
            dragOrigin: state.compartmentDragOrigin,
            colorScheme: state.traits.isDark ? .dark : .light
        )
    } }
}
