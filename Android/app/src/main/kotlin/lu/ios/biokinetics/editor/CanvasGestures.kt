package lu.ios.biokinetics.editor

import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.systemGestures
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.pointer.AwaitPointerEventScope
import androidx.compose.ui.input.pointer.PointerInputChange
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Density
import kotlin.math.abs
import kotlinx.coroutines.CoroutineScope
import lu.ios.biokinetics.shared.CanvasAction

/** How far a finger goes before it is dragging, not tapping. */
private const val DRAG_THRESHOLD = 4f

/** Half the side of the square that takes the taps in the middle of an arrow. */
private const val LINK_REACH = 22f

/**
 * The fingers on the canvas. On a compartment one drags it; anywhere else they move and zoom the canvas, and the shared code does
 * the sums: this only says where they are. A tap picks what's under it, and two put the canvas back in the middle.
 */
@Composable
internal fun Modifier.canvasGestures(store: CanvasStore, model: CanvasModel, scope: CoroutineScope): Modifier {
    // Android's own back gesture starts at the sides.
    val sides by rememberUpdatedState(WindowInsets.systemGestures)
    val direction = LocalLayoutDirection.current
    return pointerInput(store, model, direction) {
        var lastTap = 0L
        awaitEachGesture {
            val first = awaitFirstDown(requireUnconsumed = false)
            if (first.position.x < sides.getLeft(this, direction) || first.position.x > size.width - sides.getRight(this, direction)) return@awaitEachGesture

            model.catch(scope) { store.dispatch(CanvasAction.place(it.offset.x.toDouble(), it.offset.y.toDouble(), it.scale.toDouble())) }
            val middle = Offset(size.width / 2f, size.height / 2f)
            val point = (first.position - middle) / density
            val node = model.nodeAt(point)
            if (node != null) {
                drag(first, node, store, model)
            } else if (!moveCanvas(first, middle, store)) {
                val isSecond = first.uptimeMillis - lastTap < viewConfiguration.doubleTapTimeoutMillis
                lastTap = if (isSecond) 0 else first.uptimeMillis
                model.tapped(point)?.let(store::dispatch)
                if (isSecond) model.ease(scope) { store.dispatch(CanvasAction.recenter()) }
            }
        }
    }
}

/** The compartment at [point], in dp from the middle; the one drawn last where two overlap. */
private fun CanvasModel.nodeAt(point: Offset): Int? = boxes.indices.lastOrNull { index ->
    val box = boxes[index]
    val from = point - layout.place(box.center)
    abs(from.x) <= box.size.width * layout.scale / 2 && abs(from.y) <= box.size.height * layout.scale / 2
}

/** What a tap beside the compartments picks: the middle of an arrow, or the arrow onto a compartment that takes something in. */
private fun CanvasModel.tapped(point: Offset): CanvasAction? {
    val link = linkBoxes.chunked(2).indexOfLast { (from, to) ->
        val away = point - (layout.place(from.center) + layout.place(to.center)) / 2f
        abs(away.x) <= LINK_REACH && abs(away.y) <= LINK_REACH
    }
    if (link >= 0) return CanvasAction.selectTransfer(link.toLong())
    return nodes.indices.lastOrNull { index ->
        val box = boxes.getOrNull(index)
        nodes[index].isIntake && box != null && layout.place(box.center).let { center ->
            val top = center.y - box.size.height * layout.scale / 2
            abs(point.x - center.x) <= LINK_REACH && point.y in (top - maxOf(LINK_REACH * 2, box.size.height * layout.scale * 0.55f))..top
        }
    }?.let { CanvasAction.selectCompartment(nodes[it].id) }
}

/** Follows [first] with the compartment under it, or picks it when the finger hardly moved. */
private suspend fun AwaitPointerEventScope.drag(first: PointerInputChange, node: Int, store: CanvasStore, model: CanvasModel) {
    val id = model.nodes.getOrNull(node)?.id ?: return
    val origin = model.boxes[node].center
    val scale = model.layout.scale
    var isDragging = false
    while (true) {
        val finger = awaitPointerEvent().changes.firstOrNull { it.id == first.id } ?: break
        val moved = (finger.position - first.position) / density
        if (!isDragging && moved.getDistance() >= DRAG_THRESHOLD) {
            isDragging = true
            store.dispatch(CanvasAction.beginDrag(id, origin.x.toDouble(), origin.y.toDouble()))
        }
        if (isDragging) {
            val to = origin + moved / scale
            store.dispatch(CanvasAction.drag(id, to.x.toDouble(), to.y.toDouble()))
        }
        finger.consume()
        if (!finger.pressed) break
    }
    store.dispatch(if (isDragging) CanvasAction.endDrag() else CanvasAction.selectCompartment(id))
}

/** Says where every finger is until the last one lifts; whether they went anywhere. */
private suspend fun AwaitPointerEventScope.moveCanvas(first: PointerInputChange, middle: Offset, store: CanvasStore): Boolean {
    fun send(fingers: List<PointerInputChange>) = store.dispatch(
        CanvasAction.touch(
            fingers.flatMap { listOf(it.id.value.toDouble(), (it.position.x / density).toDouble(), (it.position.y / density).toDouble()) }.toDoubleArray(),
            (middle.x / density).toDouble(),
            (middle.y / density).toDouble(),
        ),
    )
    var hasMoved = false
    send(listOf(first))
    while (true) {
        val fingers = awaitPointerEvent().changes
        val down = fingers.filter { it.pressed }
        if (fingers.size > 1 || (fingers[0].position - first.position).getDistance() / density > DRAG_THRESHOLD) hasMoved = true
        // Android guesses a little ahead of a moving finger, but lifts it where it really was: that place counts too.
        if (hasMoved && down.size < fingers.size) send(fingers.filter { it.pressed || it.previousPressed })
        if (down.isEmpty()) break
        if (hasMoved) send(down)
        fingers.forEach { it.consume() }
    }
    store.dispatch(CanvasAction.endTouch())
    return hasMoved
}

/** Measures with [constraints] of its own. */
internal fun Modifier.layoutAs(constraints: Density.(Constraints) -> Constraints): Modifier = layout { measurable, given ->
    val placeable = measurable.measure(constraints(given))
    layout(placeable.width, placeable.height) { placeable.place(0, 0) }
}
