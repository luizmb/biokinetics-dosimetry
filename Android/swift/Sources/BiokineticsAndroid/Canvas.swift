import AppDomain
import EditorFeature

/// What the canvas draws, made again on every move of a finger. The numbers come packed: a call for each one, for each
/// compartment, on every frame would cost more than drawing them.
public struct CanvasState: Sendable, Equatable {
    let state: EditorFeature.CanvasState

    public var isGraphPaper: Bool { state.drawsGraphPaper }
    public var isShowingRates: Bool { state.showKValues }
    /// The committed layout, then the pinch in progress over it: offset x, y, scale; pinch offset x, y, scale.
    public func transform() -> [Double] {
        [state.offset.x, state.offset.y, state.scale, state.pinchOffset.x, state.pinchOffset.y, state.pinchScale]
    }
    /// Each compartment's centre and size, in canvas units: x, y, width, height.
    public func boxes() -> [Double] {
        state.nodes.flatMap { [$0.box.center.x, $0.box.center.y, $0.box.width, $0.box.height] }
    }
    /// What the compartments say, which no gesture changes.
    public var nodes: [CanvasNode] { state.nodes.map { CanvasNode($0, isDragged: state.dragOrigin?.id == $0.id) } }
    /// Each transfer's ends: centre and size of where it starts, then of where it goes.
    public func linkBoxes() -> [Double] {
        state.links.flatMap { link in [link.from, link.to].flatMap { [$0.center.x, $0.center.y, $0.width, $0.height] } }
    }
    public func linkHues() -> [Double] { state.links.map(\.fromTint.hue) }
    /// The selected transfer's index; -1 for none.
    public var selectedLink: Int { state.links.first(where: \.isSelected)?.id ?? -1 }
    /// Where the dragged compartment stood when the drag began: x, y. Empty between drags.
    public func dragOrigin() -> [Double] { state.dragOrigin.map { [$0.x, $0.y] } ?? [] }
}

public struct CanvasNode: Sendable, Equatable {
    public let id: String
    public let name: String
    public let hue: Double
    public let isSelected: Bool
    public let isDragged: Bool
    public let isTracked: Bool
    public let isIntake: Bool
    public let isDisposed: Bool
    /// The fraction taken in, on its arrow.
    public let intakeText: String?

    init(_ node: EditorFeature.CanvasNode, isDragged: Bool) {
        id = node.id
        name = node.name
        hue = node.tint.hue
        isSelected = node.isSelected
        self.isDragged = isDragged
        isTracked = node.follow
        isIntake = node.intake
        isDisposed = node.dispose
        intakeText = node.intakeText
    }
}

public struct CanvasAction: Sendable {
    let action: EditorFeature.ViewAction

    private init(_ action: EditorFeature.ViewAction) { self.action = action }

    public static func selectCompartment(_ id: String) -> CanvasAction { .init(.selectCompartment(id)) }
    public static func selectTransfer(_ index: Int) -> CanvasAction { .init(.selectLink(index)) }
    public static func beginDrag(_ compartment: String, _ x: Double, _ y: Double) -> CanvasAction { .init(.beginCompartmentDrag(id: compartment, x: x, y: y)) }
    public static func drag(_ compartment: String, _ x: Double, _ y: Double) -> CanvasAction { .init(.moveCompartment(id: compartment, x: x, y: y)) }
    public static func endDrag() -> CanvasAction { .init(.endCompartmentDrag) }
    /// Every finger on the canvas as id, x, y, with the middle of the canvas.
    public static func touch(_ fingers: [Double], _ centerX: Double, _ centerY: Double) -> CanvasAction {
        .init(.canvasTouchesChanged(EditorFeature.CanvasTouches(
            touches: Dictionary(
                stride(from: 0, to: fingers.count - 2, by: 3).map { (Int(fingers[$0]), EditorFeature.CanvasPoint(x: fingers[$0 + 1], y: fingers[$0 + 2])) },
                uniquingKeysWith: { first, _ in first }
            ),
            viewCenter: EditorFeature.CanvasPoint(x: centerX, y: centerY)
        )))
    }
    public static func endTouch() -> CanvasAction { .init(.canvasTouchesEnded) }
    /// Puts the canvas somewhere at once: where a finger caught it on its way back to the middle.
    public static func place(_ offsetX: Double, _ offsetY: Double, _ scale: Double) -> CanvasAction {
        .init(.setCanvasTransform(offsetX: offsetX, offsetY: offsetY, scale: scale))
    }
    public static func recenter() -> CanvasAction { .init(.setCanvasTransform(offsetX: 0, offsetY: 0, scale: 1)) }
}
