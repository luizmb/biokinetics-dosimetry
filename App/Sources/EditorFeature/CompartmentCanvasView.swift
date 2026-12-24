#if canImport(SwiftUI)
import AppDomain
import SwiftUI
import Vitral

// MARK: - CompartmentCanvasView (pure)

/// All rendering is in SCREEN-SPACE so nothing ever extends outside the
/// viewport, eliminating every variant of the "drawingGroup clips off-screen
/// content" bug.
///
/// Coordinate mapping (canvas → screen):
///   sx = (cx - 450) * scale + geo.width/2  + offsetX
///   sy = (cy - 310) * scale + geo.height/2 + offsetY
///
/// The content is laid out without the offset and moved by it as a whole.
struct CompartmentCanvasView: View {
    let state: EditorFeature.CanvasState
    var onSelectCompartment: (String?) -> Void
    var onSelectLink:         (Int?) -> Void
    var onMoveCompartment:    (String, Double, Double) -> Void
    var onBeginCompartmentDrag: (String, Double, Double) -> Void
    var onEndCompartmentDrag:   () -> Void
    var onCanvasTouches:        (EditorFeature.CanvasTouches) -> Void
    var onEndCanvasTouches:     () -> Void
    var onSetCanvasTransform:   (Double, Double, Double) -> Void

    private var isDark: Bool { state.isDark }
    private var colorScheme: ColorScheme { ColorScheme(isDark: isDark) }
    private var scale: CGFloat { CGFloat(state.scale) }

    var body: some View {
        GeometryReader { geo in
            let s  = scale
            let ox = CGFloat(state.offset.x), oy = CGFloat(state.offset.y)
            let hw = geo.size.width / 2, hh = geo.size.height / 2

            ZStack {
            // ── Graph paper — outside the pinch image and drawn at the pinch in progress, so a
            // zoom-out never shows past its edge (it's one cheap drawing, no glass) ──
            if state.drawsGraphPaper {
            Backdrop(.grid(
                origin: CGPoint(
                    x: (screenPt(.zero, hw: hw, hh: hh, s: s, ox: ox, oy: oy).x - hw) * state.pinchScale + hw + state.pinchOffset.x,
                    y: (screenPt(.zero, hw: hw, hh: hh, s: s, ox: ox, oy: oy).y - hh) * state.pinchScale + hh + state.pinchOffset.y
                ),
                scale: s * state.pinchScale
            ))
            }
            CanvasContent(
                nodes: state.nodes, links: state.links, showKValues: state.showKValues, dragOrigin: state.dragOrigin,
                isDark: isDark, scale: s, viewSize: geo.size, space: Self.canvasSpace,
                onSelectCompartment: onSelectCompartment, onSelectLink: onSelectLink,
                onMoveCompartment: onMoveCompartment, onBeginCompartmentDrag: onBeginCompartmentDrag,
                onEndCompartmentDrag: onEndCompartmentDrag
            )
            // A pan changes nothing in the content but its place, so SwiftUI skips it and moves it as one.
            .equatable()
            .geometryGroup()
            .offset(x: ox, y: oy)
            // A pinch in progress moves the whole committed layout as one image, about the view's
            // centre: the glass keeps its geometry, so nothing is rebuilt until the fingers lift.
            .scaleEffect(state.pinchScale)
            .offset(x: state.pinchOffset.x, y: state.pinchOffset.y)
            }
            .contentShape(Rectangle())
            .coordinateSpace(.named(Self.canvasSpace))
            // Gestures live on the same ZStack that contains the nodes so child
            // drag gestures (node move) correctly suppress the pan gesture.
            // Every finger's position, as it moves: SwiftUI's pinch reports neither where the
            // fingers are now nor lets a drag keep reporting under it, so the pair couldn't pan.
            // The view only forwards the points; the reducer pans by their centre and zooms by
            // their spread. Fires on first contact, with no recognition threshold to wait for.
            .gesture(
                SpatialEventGesture()
                    .onChanged { events in
                        let touches = Dictionary(
                            events.filter { $0.phase == .active }.map { ($0.id.hashValue, EditorFeature.CanvasPoint(x: Double($0.location.x), y: Double($0.location.y))) },
                            uniquingKeysWith: { first, _ in first }
                        )
                        onCanvasTouches(EditorFeature.CanvasTouches(touches: touches, viewCenter: EditorFeature.CanvasPoint(x: Double(hw), y: Double(hh))))
                    }
                    .onEnded { _ in onEndCanvasTouches() }
            )
            #if os(iOS)
            // A trackpad's two fingers are not touches: a scroll pans and a pinch zooms, reported
            // as the touches they stand for, so the reducer's one pan and pinch serves them too.
            .gesture(TrackpadScroll(viewCenter: CGPoint(x: hw, y: hh), changed: onCanvasTouches, ended: onEndCanvasTouches))
            .gesture(TrackpadPinch(viewCenter: CGPoint(x: hw, y: hh), changed: onCanvasTouches, ended: onEndCanvasTouches))
            #endif
            // Simultaneous, so the pinch never waits for a double tap to fail.
            .simultaneousGesture(TapGesture(count: 2).onEnded { onSetCanvasTransform(0, 0, 1) })
        }
        .clipped()
    }

    private static let canvasSpace = "compartmentCanvas"

    /// Where a canvas-space point is on the screen.
    private func screenPt(_ p: CGPoint, hw: CGFloat, hh: CGFloat, s: CGFloat, ox: CGFloat, oy: CGFloat) -> CGPoint {
        CGPoint(x: (p.x - 450) * s + hw + ox, y: (p.y - 310) * s + hh + oy)
    }
}

// MARK: - CanvasContent

/// What's on the canvas, where it is before the pan. Compared by what it draws: its actions only
/// forward to the store, so which closures they are makes no difference.
private struct CanvasContent: View, @MainActor Equatable {
    let nodes: [EditorFeature.CanvasNode]
    let links: [EditorFeature.CanvasLink]
    let showKValues: Bool
    let dragOrigin: EditorFeature.CompartmentDragOrigin?
    let isDark: Bool
    let scale: CGFloat
    let viewSize: CGSize
    /// The space a drag is measured in: the canvas's, which doesn't move with a node.
    let space: String
    let onSelectCompartment: (String?) -> Void
    let onSelectLink: (Int?) -> Void
    let onMoveCompartment: (String, Double, Double) -> Void
    let onBeginCompartmentDrag: (String, Double, Double) -> Void
    let onEndCompartmentDrag: () -> Void

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.nodes == rhs.nodes && lhs.links == rhs.links && lhs.showKValues == rhs.showKValues && lhs.dragOrigin == rhs.dragOrigin
            && lhs.isDark == rhs.isDark && lhs.scale == rhs.scale && lhs.viewSize == rhs.viewSize
    }

    private var colorScheme: ColorScheme { ColorScheme(isDark: isDark) }

    var body: some View {
        let s = scale
        ZStack {
            // ── Intake arrows — bold arrows from above for intake compartments ──
            ForEach(nodes.filter(\.intake)) { comp in
                let sz  = size(comp.box)
                let sp  = place(comp.box)
                let len = sz.height * 0.55 * s          // ~half compartment height
                let tail = CGPoint(x: sp.x, y: sp.y - sz.height/2*s - len)
                let intakeColor = Color(.success, scheme: colorScheme)

                // Shaft
                Path { p in
                    p.move(to: tail)
                    p.addLine(to: CGPoint(x: sp.x, y: sp.y - sz.height/2*s - 8))
                }
                .stroke(intakeColor, style: StrokeStyle(lineWidth: 3.5 * lineScale(s), lineCap: .round))
                .allowsHitTesting(false)

                // Arrowhead (reuse existing helper)
                screenArrowHead(from: tail, to: sp, dstSize: sz, scale: s)
                    .fill(intakeColor)
                    .allowsHitTesting(false)

                // Fraction label
                if let fraction = comp.intakeText, s >= 0.5 {
                    Text(verbatim: fraction)
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundStyle(intakeColor)
                        .padding(.horizontal, 4).padding(.vertical, 1)
                        .background(Color(.selectedSurface, scheme: colorScheme), in: Capsule())
                        .position(x: sp.x + sz.width/2*s*0.5 + 10,
                                  y: (tail.y + sp.y - sz.height/2*s) / 2)
                        .allowsHitTesting(false)
                }

                // Tap target — selects the compartment
                Color.clear
                    .frame(width: 44, height: max(44, len))
                    .contentShape(Rectangle())
                    .position(x: sp.x, y: tail.y + len/2)
                    .highPriorityGesture(TapGesture().onEnded {
                        onSelectCompartment(comp.id)
                    })
            }

            // ── Links — one shape for all their lines and one for their heads: a view for each
            // made a large model's every move rebuild hundreds. The ways back are shapes of their
            // own, over the ways there, so a pair linked both ways stands out darker ──
            let plain = links.filter { !$0.isSelected }
            let back = waysBack(plain)
            arrows(plain.filter { !back.contains($0.id) }, width: 1.4, color: Color.primary.opacity(0.5))
            arrows(plain.filter { back.contains($0.id) }, width: 1.4, color: Color.primary.opacity(0.5))
            ForEach(links.filter(\.isSelected)) { arrows([$0], width: 2, color: $0.fromTint.indicator(dark: isDark)) }

            // ── K labels ──────────────────────────────────────────────────
            ForEach(links.filter { showKValues || $0.isSelected }) { link in
                let mid = middle(of: link)
                Text("K\(link.id + 1)")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundStyle(link.isSelected
                                     ? link.fromTint.indicator(dark: isDark)
                                     : Color(.inkMuted, scheme: colorScheme))
                    .padding(.horizontal, 4).padding(.vertical, 1)
                    .background(Color(.selectedSurface, scheme: colorScheme), in: Capsule())
                    .position(x: mid.x, y: mid.y - 12)
                    .allowsHitTesting(false)
            }

            // ── Link tap targets — one area made of all of them; the nearest link is the one tapped ──
            Color.clear
                .contentShape(targets)
                .highPriorityGesture(SpatialTapGesture().onEnded { tap in
                    // Backwards, so of a pair linked both ways it's the later link, the one on top.
                    let nearest = links.reversed().min { distance(tap.location, middle(of: $0)) < distance(tap.location, middle(of: $1)) }
                    if let nearest { onSelectLink(nearest.id) }
                })

            // ── Compartment nodes — screen-space positioning ───────────────
            // One container for every node: a single glass render pass, and nodes dragged
            // over each other fuse into one piece of glass.
            GlassEffectContainer(spacing: 6) {
            ZStack {
            ForEach(nodes) { comp in
                let sz = size(comp.box)
                let sp = place(comp.box)
                CompartmentNode(
                    comp: comp, size: sz, scale: s,
                    isDragging: dragOrigin?.id == comp.id, colorScheme: colorScheme
                )
                    // The node's own rounded shape is its touch area. Attached after
                    // `.position` (which fills the whole canvas) every node competed for every
                    // touch: overlapping nodes moved together and drags fought the pan.
                    .contentShape(RoundedRectangle(cornerRadius: 14 * s, style: .continuous))
                    // One gesture for tap and drag: a tap gesture beside the drag made every
                    // drag wait for the tap to fail (~200 ms) before the node moved. A release
                    // that never travelled 4 pt is the tap. High priority so a touch that
                    // starts on a node drags it rather than panning; measured in the canvas'
                    // space, which doesn't move with the node.
                    .highPriorityGesture(
                        DragGesture(minimumDistance: 0, coordinateSpace: .named(space))
                            .onChanged { val in
                                let drag = dragOrigin.flatMap { $0.id == comp.id ? $0 : nil }
                                guard drag != nil || hypot(val.translation.width, val.translation.height) >= 4 else { return }
                                let ox2 = drag?.x ?? comp.box.center.x
                                let oy2 = drag?.y ?? comp.box.center.y
                                if drag == nil { onBeginCompartmentDrag(comp.id, comp.box.center.x, comp.box.center.y) }
                                // translation is in screen units; divide by scale → canvas units
                                onMoveCompartment(
                                    comp.id,
                                    ox2 + Double(val.translation.width  / s),
                                    oy2 + Double(val.translation.height / s)
                                )
                            }
                            .onEnded { val in
                                if hypot(val.translation.width, val.translation.height) < 4 {
                                    onSelectCompartment(comp.id)
                                } else {
                                    onEndCompartmentDrag()
                                }
                            }
                    )
                    // Drawing order stays the model's: reordering glass inside the container
                    // re-inserts it, which played the shrink-and-grow transition on drag start.
                    .position(x: sp.x, y: sp.y)
            }
            }
            .frame(width: viewSize.width, height: viewSize.height)
            }
        }
    }

    @ViewBuilder
    private func arrows(_ links: [EditorFeature.CanvasLink], width: CGFloat, color: Color) -> some View {
        links.reduce(into: Path()) { path, link in
            path.addPath(screenArrowLine(from: place(link.from), to: place(link.to), srcSize: size(link.from), dstSize: size(link.to), scale: scale))
        }
        .stroke(color, style: StrokeStyle(lineWidth: width * lineScale(scale), lineCap: .round))
        .allowsHitTesting(false)
        links.reduce(into: Path()) { path, link in
            path.addPath(screenArrowHead(from: place(link.from), to: place(link.to), dstSize: size(link.to), scale: scale))
        }
        .fill(color)
        .allowsHitTesting(false)
    }

    /// The links between two compartments an earlier one already joins.
    private func waysBack(_ links: [EditorFeature.CanvasLink]) -> Set<Int> {
        links.reduce(into: (joined: Set<[Double]>(), back: Set<Int>())) { seen, link in
            let ends = [[link.from.center.x, link.from.center.y], [link.to.center.x, link.to.center.y]]
            let pair = ends.sorted { $0.lexicographicallyPrecedes($1) }.flatMap { $0 }
            if !seen.joined.insert(pair).inserted { seen.back.insert(link.id) }
        }.back
    }

    private func middle(of link: EditorFeature.CanvasLink) -> CGPoint {
        let from = place(link.from), to = place(link.to)
        return CGPoint(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2)
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }

    /// A 44-point square on the middle of every link.
    private var targets: Path {
        links.reduce(into: Path()) { path, link in
            let mid = middle(of: link)
            path.addRect(CGRect(x: mid.x - 22, y: mid.y - 22, width: 44, height: 44))
        }
    }

    // MARK: - Helpers

    /// Arrowheads follow the zoom, within limits, so they neither swamp a zoomed-out model nor
    /// vanish zoomed in.
    private func markScale(_ s: CGFloat) -> CGFloat { min(1.4, max(0.3, s)) }

    /// Lines thin out zoomed out, down to half width, and never thicken.
    private func lineScale(_ s: CGFloat) -> CGFloat { min(1, max(0.5, s)) }

    /// Where a box's centre is on the screen, before the pan.
    private func place(_ box: EditorFeature.CanvasBox) -> CGPoint {
        CGPoint(x: (box.center.x - 450) * scale + viewSize.width / 2, y: (box.center.y - 310) * scale + viewSize.height / 2)
    }

    private func size(_ box: EditorFeature.CanvasBox) -> CGSize { CGSize(width: box.width, height: box.height) }

    // MARK: - Arrow geometry (screen-space, correct rectangle intersection)

    /// Distance from centre to the edge of a rectangle in direction (ux, uy).
    /// This is the correct formula for a rectangle — not an ellipse approximation.
    private func edgeDist(ux: CGFloat, uy: CGFloat, hw: CGFloat, hh: CGFloat) -> CGFloat {
        let ax = abs(ux), ay = abs(uy)
        if ax < 1e-6 { return hh }
        if ay < 1e-6 { return hw }
        return min(hw / ax, hh / ay)
    }

    private func screenArrowLine(from s: CGPoint, to e: CGPoint,
                                  srcSize: CGSize, dstSize: CGSize,
                                  scale: CGFloat) -> Path {
        let dx = e.x-s.x, dy = e.y-s.y, len = sqrt(dx*dx+dy*dy)
        guard len > 1 else { return Path() }
        let ux = dx/len, uy = dy/len
        let tSrc = edgeDist(ux: ux, uy: uy, hw: srcSize.width/2*scale, hh: srcSize.height/2*scale)
        let tDst = edgeDist(ux: ux, uy: uy, hw: dstSize.width/2*scale, hh: dstSize.height/2*scale)
        var p = Path()
        p.move(to:    CGPoint(x: s.x + ux*tSrc, y: s.y + uy*tSrc))
        p.addLine(to: CGPoint(x: e.x - ux*tDst, y: e.y - uy*tDst))
        return p
    }

    private func screenArrowHead(from s: CGPoint, to e: CGPoint,
                                  dstSize: CGSize, scale: CGFloat) -> Path {
        let dx = e.x-s.x, dy = e.y-s.y, len = sqrt(dx*dx+dy*dy)
        guard len > 1 else { return Path() }
        let ux = dx/len, uy = dy/len, nx = -uy, ny = ux
        let tDst = edgeDist(ux: ux, uy: uy, hw: dstSize.width/2*scale, hh: dstSize.height/2*scale)
        let tip = CGPoint(x: e.x - ux*tDst, y: e.y - uy*tDst)
        let sz: CGFloat = 7 * markScale(scale)
        var p = Path()
        p.move(to: tip)
        p.addLine(to: CGPoint(x: tip.x-ux*sz+nx*sz*0.5, y: tip.y-uy*sz+ny*sz*0.5))
        p.addLine(to: CGPoint(x: tip.x-ux*sz-nx*sz*0.5, y: tip.y-uy*sz-ny*sz*0.5))
        p.closeSubpath()
        return p
    }
}
// MARK: - CompartmentNode

private struct CompartmentNode: View {
    let comp: EditorFeature.CanvasNode
    /// In canvas units.
    let size: CGSize
    let scale: CGFloat
    /// The node being dragged brightens. From the store, so only that node does: the glass's own
    /// `.interactive()` lit every glass shape under the finger.
    let isDragging: Bool
    /// The screen's appearance, from its parent's view state.
    let colorScheme: ColorScheme
    private var dark: Bool { colorScheme == .dark }

    /// The glass is cut at the node's on-screen size and only the content inside is scaled: a
    /// `scaleEffect` over the glass grew the glass while its content stayed drawn at 1×.
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14 * scale, style: .continuous)
        ZStack {
            label
                .frame(width: size.width, height: size.height)
                .scaleEffect(scale)
        }
        .frame(width: size.width * scale, height: size.height * scale)
        .clipShape(shape)
        // The system's clear glass (it bends what's behind), barely tinted with the compartment's colour, with a hint of Aqua's gloss and glow.
        .finish(.glass(GlassToken(.clear, tint: glassTint)).sheen(gloss: 0.2, glow: 0.2), in: shape)
        // No animation on the drag starting: the first move lands in the same update, and an
        // animated one let the container ease the glass after its edge, which already stood at
        // the finger: the outline went and the glass caught up a moment later.
    }

    private var label: some View {
        VStack(spacing: 4) {
            Text(comp.name.trimmingCharacters(in: .whitespacesAndNewlines))
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.primary.opacity(0.72))
                .lineLimit(2)
                .multilineTextAlignment(.center)
            HStack(spacing: 4) {
                if comp.follow { dot(.blue) }
                if comp.dispose { dot(.orange) }
                if comp.intake { dot(.green) }
            }
        }
        .padding(.horizontal, 8)
    }

    /// No border: the glass edge is the outline. Selection and dragging show as a deeper tint.
    private var glassTint: ColorToken {
        isDragging ? ColorToken.fixedWhite.opacity(dark ? 0.25 : 0.55)
            : comp.tint.indicatorToken.opacity(comp.isSelected ? 0.22 : 0.04)
    }

    private func dot(_ c: Color) -> some View {
        Circle().fill(c.opacity(0.7)).frame(width: 5, height: 5)
    }
}

#if os(iOS)
import UIKit

/// A trackpad's (or a mouse wheel's) scroll, as the one finger it stands for: the finger starts
/// at the canvas's middle and moves by the scroll, so the reducer pans by it as by a touch. Scrolls
/// only; a finger on the glass is the canvas's own touches.
private struct TrackpadScroll: UIGestureRecognizerRepresentable {
    let viewCenter: CGPoint
    let changed: (EditorFeature.CanvasTouches) -> Void
    let ended: () -> Void

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let recognizer = UIPanGestureRecognizer()
        recognizer.allowedScrollTypesMask = .all
        recognizer.allowedTouchTypes = []
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed:
            let moved = recognizer.translation(in: recognizer.view)
            changed(EditorFeature.CanvasTouches(
                touches: [TrackpadTouch.scroll: EditorFeature.CanvasPoint(x: Double(viewCenter.x + moved.x), y: Double(viewCenter.y + moved.y))],
                viewCenter: EditorFeature.CanvasPoint(x: Double(viewCenter.x), y: Double(viewCenter.y))
            ))
        case .ended, .cancelled, .failed:
            ended()
        default:
            break
        }
    }
}

/// A trackpad's pinch, as the two fingers it stands for: either side of the pointer, as far apart
/// as the pinch has spread them, so the reducer zooms about the pointer as about a pair of touches.
/// The trackpad's only; a pinch on the glass is the canvas's own touches.
private struct TrackpadPinch: UIGestureRecognizerRepresentable {
    let viewCenter: CGPoint
    let changed: (EditorFeature.CanvasTouches) -> Void
    let ended: () -> Void

    /// Half the distance between the two stand-in fingers when the pinch begins.
    private static let reach = 100.0

    func makeUIGestureRecognizer(context: Context) -> UIPinchGestureRecognizer {
        let recognizer = UIPinchGestureRecognizer()
        recognizer.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.indirectPointer.rawValue)]
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPinchGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed:
            let pointer = context.converter.location(in: .local)
            let reach = Self.reach * Double(recognizer.scale)
            changed(EditorFeature.CanvasTouches(
                touches: [
                    TrackpadTouch.pinchLeft: EditorFeature.CanvasPoint(x: Double(pointer.x) - reach, y: Double(pointer.y)),
                    TrackpadTouch.pinchRight: EditorFeature.CanvasPoint(x: Double(pointer.x) + reach, y: Double(pointer.y)),
                ],
                viewCenter: EditorFeature.CanvasPoint(x: Double(viewCenter.x), y: Double(viewCenter.y))
            ))
        case .ended, .cancelled, .failed:
            ended()
        default:
            break
        }
    }
}

/// Ids for the stand-in fingers, apart from any real touch's.
private enum TrackpadTouch {
    static let scroll = -1
    static let pinchLeft = -2
    static let pinchRight = -3
}
#endif
#endif
