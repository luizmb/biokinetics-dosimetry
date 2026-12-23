package lu.ios.biokinetics.editor

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.AnimationVector3D
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.TwoWayConverter
import androidx.compose.animation.core.spring
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.State
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.scale
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.DpOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.launch
import lu.ios.biokinetics.shared.CanvasAction
import lu.ios.biokinetics.shared.CanvasNode
import lu.ios.biokinetics.shared.CanvasState
import lu.ios.biokinetics.ui.Tint
import lu.ios.biokinetics.ui.orNull
import lu.ios.vitral.Backdrop
import lu.ios.vitral.BackdropStyle
import lu.ios.vitral.Finish
import lu.ios.vitral.Glass
import lu.ios.vitral.VitralTheme
import lu.ios.vitral.finish
import org.swiftrex.compose.ViewStore

typealias CanvasStore = ViewStore<CanvasState, CanvasAction>

/** The point of the model in the middle of a canvas that hasn't been moved. */
private val Middle = Offset(450f, 310f)

/** Where the canvas is: [offset], in dp, and [scale]. Both a layout and a movement of one, about the middle of the canvas. */
@Immutable
internal data class Placement(val offset: Offset, val scale: Float) {
    /** A point of the model, in dp from the middle of the canvas. */
    fun place(point: Offset) = (point - Middle) * scale + offset

    /** This layout after [movement]. */
    fun moved(movement: Placement) = Placement(offset * movement.scale + movement.offset, scale * movement.scale)

    companion object {
        val Still = Placement(Offset.Zero, 1f)
        val Converter = TwoWayConverter<Placement, AnimationVector3D>(
            { AnimationVector3D(it.offset.x, it.offset.y, it.scale) },
            { Placement(Offset(it.v1, it.v2), it.v3) },
        )
    }
}

/** A compartment's place in the model, in the model's units. */
internal data class NodeBox(val center: Offset, val size: Size)

/** What the canvas shows, each part changing on its own: a finger moving one compartment redraws that one and the arrows. */
@Stable
internal class CanvasModel(
    layout: State<Placement>,
    pinch: State<Placement>,
    boxes: State<List<NodeBox>>,
    linkBoxes: State<List<NodeBox>>,
    nodes: State<List<CanvasNode>>,
    private val easing: Animatable<Placement, AnimationVector3D>,
) {
    /** What the store holds. */
    val layout by layout
    val boxes by boxes
    val linkBoxes by linkBoxes
    val nodes by nodes
    private val pinch by pinch

    /** What the fingers, or the way back to the middle, add to [layout]: the whole picture moves by it, as one. */
    val movement get() = pinch.moved(easing.value)

    /** Moves the layout with [change] and eases there from where it was. */
    fun ease(scope: CoroutineScope, change: () -> Unit) {
        val before = layout.moved(movement)
        change()
        val after = layout
        val ratio = before.scale / after.scale
        scope.launch(start = CoroutineStart.UNDISPATCHED) {
            easing.snapTo(Placement(before.offset - after.offset * ratio, ratio))
            easing.animateTo(Placement.Still, spring(stiffness = Spring.StiffnessMediumLow))
        }
    }

    /** Stops where it is on its way: [place] stores that, so a finger takes over without a jump. */
    fun catch(scope: CoroutineScope, place: (Placement) -> Unit) {
        if (!easing.isRunning) return
        val here = layout.moved(easing.value)
        scope.launch(start = CoroutineStart.UNDISPATCHED) { easing.snapTo(Placement.Still) }
        place(here)
    }
}

private fun CanvasState.placement(at: Int) = transform().let { Placement(Offset(it[at].toFloat(), it[at + 1].toFloat()), it[at + 2].toFloat()) }

private fun DoubleArray.boxes() = List(size / 4) { NodeBox(Offset(this[it * 4].toFloat(), this[it * 4 + 1].toFloat()), Size(this[it * 4 + 2].toFloat(), this[it * 4 + 3].toFloat())) }

/** The model drawn: its compartments, and the transfers between them as arrows. Everything on it can be moved with the fingers. */
@Composable
fun ModelCanvas(store: CanvasStore, modifier: Modifier = Modifier) {
    val layout = store.select { it.placement(0) }
    val pinch = store.select { it.placement(3) }
    val boxes = store.select { it.boxes().boxes() }
    val linkBoxes = store.select { it.linkBoxes().boxes() }
    val nodes = store.select { it.nodes.asList() }
    val model = remember(store) { CanvasModel(layout, pinch, boxes, linkBoxes, nodes, Animatable(Placement.Still, Placement.Converter)) }
    val scope = rememberCoroutineScope()
    val isGraphPaper by store.select { it.isGraphPaper }

    Box(modifier.fillMaxSize().clipToBounds().canvasGestures(store, model, scope)) {
        if (isGraphPaper) GraphPaper(model)
        Box(
            Modifier.fillMaxSize().graphicsLayer {
                val movement = model.movement
                scaleX = movement.scale
                scaleY = movement.scale
                translationX = movement.offset.x * density
                translationY = movement.offset.y * density
            },
        ) {
            Arrows(store, model)
            Compartments(model) { store.dispatch(CanvasAction.selectCompartment(it)) }
        }
    }
}

/** Slides and zooms with the model. It is outside the picture the fingers move, so it always fills the screen. */
@Composable
private fun GraphPaper(model: CanvasModel) = BoxWithConstraints(Modifier.fillMaxSize()) {
    val shown = model.layout.moved(model.movement)
    val origin = shown.place(Offset.Zero)
    Backdrop(BackdropStyle.Grid(origin = DpOffset(maxWidth / 2 + origin.x.dp, maxHeight / 2 + origin.y.dp), scale = shown.scale))
}

@Composable
private fun Compartments(model: CanvasModel, onSelect: (String) -> Unit) {
    val nodes = model.nodes
    val scale = model.layout.scale
    Layout({ nodes.forEach { node -> key(node.id) { Compartment(node, scale) { onSelect(node.id) } } } }, Modifier.fillMaxSize()) { measurables, constraints ->
        val placeables = measurables.mapIndexed { index, measurable ->
            val size = (model.boxes.getOrNull(index)?.size ?: Size.Zero) * scale * density
            measurable.measure(Constraints.fixed(size.width.roundToInt(), size.height.roundToInt()))
        }
        layout(constraints.maxWidth, constraints.maxHeight) {
            placeables.forEachIndexed { index, placeable ->
                val box = model.boxes.getOrNull(index) ?: return@forEachIndexed
                val center = model.layout.place(box.center) * density
                placeable.place(
                    (constraints.maxWidth / 2f + center.x - placeable.width / 2f).roundToInt(),
                    (constraints.maxHeight / 2f + center.y - placeable.height / 2f).roundToInt(),
                )
            }
        }
    }
}

/** A compartment on clear glass, barely tinted with its colour: deeper when it's picked, brighter while it's dragged. */
@Composable
private fun Compartment(node: CanvasNode, scale: Float, onSelect: () -> Unit) {
    val isDark = VitralTheme.colors.isDark
    val tint = when {
        node.isDragged -> Color.White.copy(alpha = if (isDark) 0.25f else 0.55f)
        else -> Tint.indicator(node.hue, isDark).copy(alpha = if (node.isSelected) 0.22f else 0.04f)
    }
    val shape = RoundedCornerShape((14 * scale).dp)
    Box(
        Modifier.finish(Finish.glass(Glass.Clear.tinted(tint)).withSheen(gloss = 0.2f, glow = 0.2f), shape).semantics(mergeDescendants = true) {
            role = Role.Button
            selected = node.isSelected
            onClick { onSelect(); true }
        },
        Alignment.Center,
    ) {
        Column(Modifier.scale(scale), Arrangement.spacedBy(4.dp), Alignment.CenterHorizontally) {
            Text(
                node.name.trim(),
                Modifier.unscaledWidth(scale),
                color = VitralTheme.colors.ink.copy(alpha = 0.72f),
                fontSize = 12.sp,
                lineHeight = 15.sp,
                fontWeight = FontWeight.Medium,
                textAlign = TextAlign.Center,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
            )
            Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                if (node.isTracked) Dot(Color(0xFF007AFF))
                if (node.isDisposed) Dot(Color(0xFFFF9500))
                if (node.isIntake) Dot(Color(0xFF34C759))
            }
        }
    }
}

/** Lays text out as wide as the compartment is before zooming, so that a line breaks at the same word at every zoom. */
private fun Modifier.unscaledWidth(scale: Float) = this then Modifier.layoutAs { constraints ->
    val width = if (scale > 0) (constraints.maxWidth / scale - 16.dp.toPx()).roundToInt().coerceAtLeast(0) else 0
    Constraints(maxWidth = width)
}

@Composable
private fun Dot(color: Color) = Spacer(Modifier.size(5.dp).background(color.copy(alpha = 0.7f), CircleShape))

/** The transfers, their names and what is taken in, all in one drawing. */
@Composable
private fun Arrows(store: CanvasStore, model: CanvasModel) {
    val hues by store.select { it.linkHues().asList() }
    val selected by store.select { it.selectedLink.toInt() }
    val isShowingRates by store.select { it.isShowingRates }
    val measurer = rememberTextMeasurer(256)
    val colors = VitralTheme.colors
    val label = remember { TextStyle(fontSize = 9.sp, fontWeight = FontWeight.SemiBold, fontFamily = FontFamily.Monospace) }

    Spacer(
        Modifier.fillMaxSize().drawBehind {
            val middle = Offset(size.width / 2, size.height / 2)
            val scale = model.layout.scale
            fun NodeBox.placed() = NodeBox(middle + model.layout.place(center) * density, size * scale * density)
            val links = model.linkBoxes.chunked(2) { (from, to) -> from.placed() to to.placed() }

            model.nodes.forEachIndexed { index, node ->
                if (node.isIntake) model.boxes.getOrNull(index)?.let { intake(it.placed(), node.intakeText.orNull(), scale, colors.success, colors.selectedSurface, measurer, label) }
            }
            links.forEachIndexed { index, (from, to) ->
                val isSelected = index == selected
                val color = if (isSelected) Tint.indicator(hues.getOrElse(index) { 0.0 }, colors.isDark) else colors.ink.copy(alpha = 0.5f)
                arrow(from, to, color, (if (isSelected) 2f else 1.4f) * lineScale(scale), scale)
            }
            links.forEachIndexed { index, (from, to) ->
                val isSelected = index == selected
                if (isShowingRates || isSelected) {
                    val color = if (isSelected) Tint.indicator(hues.getOrElse(index) { 0.0 }, colors.isDark) else colors.inkMuted
                    val at = (from.center + to.center) / 2f - Offset(0f, 12.dp.toPx())
                    capsule("K${index + 1}", at, color, colors.selectedSurface, measurer, label)
                }
            }
        },
    )
}

/** Lines thin out zoomed out, to half, and never thicken. */
private fun lineScale(scale: Float) = scale.coerceIn(0.5f, 1f)

/** Arrowheads follow the zoom, within limits. */
private fun headScale(scale: Float) = scale.coerceIn(0.3f, 1.4f)

/** From the edge of one box to the edge of the other. */
private fun DrawScope.arrow(from: NodeBox, to: NodeBox, color: Color, width: Float, scale: Float) {
    val way = to.center - from.center
    val length = way.getDistance()
    if (length <= density) return
    val along = way / length
    val tip = to.center - along * edge(along, to.size)
    drawLine(color, from.center + along * edge(along, from.size), tip, width.dp.toPx(), StrokeCap.Round)
    head(tip, along, color, scale)
}

private fun DrawScope.head(tip: Offset, along: Offset, color: Color, scale: Float) {
    val size = 7.dp.toPx() * headScale(scale)
    val back = tip - along * size
    val side = Offset(-along.y, along.x) * (size / 2)
    drawPath(
        Path().apply {
            moveTo(tip.x, tip.y)
            lineTo(back.x + side.x, back.y + side.y)
            lineTo(back.x - side.x, back.y - side.y)
            close()
        },
        color,
    )
}

/** How far a box's edge is from its middle, going [along]. */
private fun edge(along: Offset, size: Size): Float {
    val x = abs(along.x)
    val y = abs(along.y)
    return if (x < 1e-6f) size.height / 2 else if (y < 1e-6f) size.width / 2 else min(size.width / 2 / x, size.height / 2 / y)
}

/** A bold arrow down onto a compartment that takes something in, and how much. */
private fun DrawScope.intake(box: NodeBox, fraction: String?, scale: Float, color: Color, ground: Color, measurer: TextMeasurer, style: TextStyle) {
    val top = box.center.y - box.size.height / 2
    val tail = Offset(box.center.x, top - box.size.height * 0.55f)
    drawLine(color, tail, Offset(tail.x, max(tail.y, top - 8.dp.toPx())), 3.5.dp.toPx() * lineScale(scale), StrokeCap.Round)
    head(Offset(box.center.x, top), Offset(0f, 1f), color, scale)
    if (fraction != null && scale >= 0.5f) capsule(fraction, Offset(box.center.x + box.size.width / 4 + 10.dp.toPx(), (tail.y + top) / 2), color, ground, measurer, style)
}

private fun DrawScope.capsule(text: String, center: Offset, color: Color, ground: Color, measurer: TextMeasurer, style: TextStyle) {
    val measured = measurer.measure(text, style)
    val size = Size(measured.size.width + 8.dp.toPx(), measured.size.height + 2.dp.toPx())
    drawRoundRect(ground, center - Offset(size.width / 2, size.height / 2), size, CornerRadius(size.height / 2))
    drawText(measured, color, center - Offset(measured.size.width / 2f, measured.size.height / 2f))
}
