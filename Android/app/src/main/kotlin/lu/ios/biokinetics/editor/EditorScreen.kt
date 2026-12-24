package lu.ios.biokinetics.editor

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.add
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.flow.drop
import lu.ios.biokinetics.R
import lu.ios.biokinetics.shared.BiokineticsApp
import lu.ios.biokinetics.shared.CanvasAction
import lu.ios.biokinetics.shared.CanvasState
import lu.ios.biokinetics.shared.EditorAction
import lu.ios.biokinetics.shared.EditorState
import lu.ios.biokinetics.ui.AppIcon
import lu.ios.biokinetics.ui.Orange
import lu.ios.biokinetics.ui.ScreenBarHeight
import lu.ios.vitral.Backdrop
import lu.ios.vitral.BackdropStyle
import lu.ios.vitral.GlassIconButton
import lu.ios.vitral.GlassPill
import lu.ios.vitral.GlassScene
import lu.ios.vitral.PanelSide
import lu.ios.vitral.PanelToggle
import lu.ios.vitral.SegmentedPager
import lu.ios.vitral.Texture
import lu.ios.vitral.VitralTheme
import lu.ios.vitral.Workspace
import lu.ios.vitral.WorkspaceMode
import lu.ios.vitral.WorkspacePanel
import lu.ios.vitral.edgeFade
import lu.ios.vitral.tokens.PanelSizes
import org.swiftrex.compose.StoreConnection
import org.swiftrex.compose.ViewStore
import org.swiftrex.compose.rememberViewStore

typealias EditorStore = ViewStore<EditorState, EditorAction>

/** Draws a model and changes it: the canvas, what the model is made of at its start, and what is picked at its end. */
@Composable
fun EditorScreen(app: BiokineticsApp, onBack: () -> Unit) {
    val store = rememberViewStore(app) {
        StoreConnection<EditorState, EditorAction>(app.editorStore(), { EditorState.wrapMemoryAddressUnsafe(it) }) { it.`$memoryAddress`() }
    }
    // A store of its own, so that a finger on the canvas leaves the panels alone.
    val canvas = rememberViewStore(app) {
        StoreConnection<CanvasState, CanvasAction>(app.canvasStore(), { CanvasState.wrapMemoryAddressUnsafe(it) }) { it.`$memoryAddress`() }
    }
    val backdrop by store.select { it.backdrop }
    val layout by store.select { it.layout }
    val isModelOpen by store.select { it.isModelListOpen }
    val isInspectorOpen by store.select { it.isInspectorOpen }

    val isSheet = layout != "docked" && layout != "floating"

    // Graph paper is the canvas's own, sliding with it; any other backdrop sits behind.
    GlassScene({ Backdrop(if (backdrop == "graphPaper") BackdropStyle.Plain else backdropStyle(backdrop)) }, Modifier.fillMaxSize()) {
        Workspace(
            closeDescription = stringResource(R.string.common_close),
            mode = when (layout) {
                "docked" -> WorkspaceMode.Docked
                "floating" -> WorkspaceMode.Floating
                else -> WorkspaceMode.Sheet
            },
            exclusive = layout != "docked",
            // The bar stays over the panels, so what opened one closes it; only a sheet comes up in front of it.
            windowInsets = if (isSheet) WindowInsets.safeDrawing else WindowInsets.safeDrawing.add(WindowInsets(top = ScreenBarHeight)),
            start = WorkspacePanel(isModelOpen, { store.dispatch(EditorAction.showModelList(it)) }, PanelSizes.Sidebar) { ModelPanel(store) },
            end = WorkspacePanel(isInspectorOpen, { store.dispatch(EditorAction.showInspector(it)) }, PanelSizes.Inspector) { Inspector(store) },
        ) {
            val edges = WindowInsets.safeDrawing.asPaddingValues()
            Box(Modifier.fillMaxSize()) {
                ModelCanvas(canvas, Modifier.edgeFade(top = edges.calculateTopPadding() + 24.dp, bottom = edges.calculateBottomPadding() + 12.dp))
                if (isSheet) EditorBar(store, onBack)
            }
        }
        if (!isSheet) EditorBar(store, onBack)
    }
}

/** The backdrop by the name the model keeps. */
internal fun backdropStyle(name: String): BackdropStyle = when (name) {
    "graphPaper" -> BackdropStyle.Grid()
    "dots" -> BackdropStyle.Dots()
    "paper" -> BackdropStyle.Paper
    "busFloor" -> BackdropStyle.BusFloor(angle = 45f)
    "wood" -> BackdropStyle.Textured(Texture.Wood)
    "linen" -> BackdropStyle.Textured(Texture.Linen)
    "slate" -> BackdropStyle.Textured(Texture.Slate)
    "aurora" -> BackdropStyle.Aurora()
    "glow" -> BackdropStyle.Glow()
    "waves" -> BackdropStyle.Waves()
    "contours" -> BackdropStyle.Contours()
    "laser" -> BackdropStyle.Laser()
    "fractal" -> BackdropStyle.Fractal()
    else -> BackdropStyle.Plain
}

@Composable
private fun EditorBar(store: EditorStore, onBack: () -> Unit) {
    val name by store.select { it.documentName }
    val isModelOpen by store.select { it.isModelListOpen }
    val isInspectorOpen by store.select { it.isInspectorOpen }
    val issueCount by store.select { it.issueCountText }
    val severities by store.select { state -> state.issues.map { it.severity } }

    Row(
        Modifier.fillMaxWidth().windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Top + WindowInsetsSides.Horizontal))
            .heightIn(min = ScreenBarHeight).padding(horizontal = 16.dp, vertical = 8.dp),
        Arrangement.spacedBy(12.dp),
        Alignment.CenterVertically,
    ) {
        GlassIconButton(onBack) { AppIcon(R.drawable.ic_arrow_back, stringResource(R.string.common_back)) }
        GlassPill(contentPadding = PaddingValues()) {
            PanelToggle(PanelSide.Start, isModelOpen, { store.dispatch(EditorAction.showModelList(it)) }, stringResource(R.string.common_model))
            if (severities.isNotEmpty()) IssueCount(issueCount, if ("error" in severities) Orange else Color(0xFFFFCC00))
        }
        Text(
            name,
            Modifier.weight(1f).semantics { heading() },
            style = VitralTheme.typography.bodyStrong,
            textAlign = TextAlign.Center,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
        GlassPill(contentPadding = PaddingValues()) {
            PanelToggle(PanelSide.End, isInspectorOpen, { store.dispatch(EditorAction.showInspector(it)) }, stringResource(R.string.common_inspector))
        }
    }
}

@Composable
private fun IssueCount(count: String, color: Color) = Row(
    Modifier.padding(end = 12.dp).background(color.copy(alpha = 0.12f), CircleShape).height(24.dp).padding(horizontal = 7.dp),
    Arrangement.spacedBy(4.dp),
    Alignment.CenterVertically,
) {
    AppIcon(R.drawable.ic_warning_fill, stringResource(R.string.editor_issues), size = 15.dp, tint = color)
    Text(count, color = color, style = VitralTheme.typography.captionSmall, fontWeight = FontWeight.SemiBold)
}

/** A panel's page, as its segment shows it. */
internal class PanelPage(val id: String, val title: String, val icon: Int)

/** Pages under their segments, the shared state saying which: swiping to another tells it. */
@Composable
internal fun PanelPages(pages: List<PanelPage>, selected: String, onSelect: (String) -> Unit, page: @Composable (String) -> Unit) {
    val index = pages.indexOfFirst { it.id == selected }.coerceAtLeast(0)
    val pager = rememberPagerState(index) { pages.size }
    val latest by rememberUpdatedState(index)
    LaunchedEffect(index) { if (pager.targetPage != index) pager.animateScrollToPage(index) }
    LaunchedEffect(pager) { snapshotFlow { pager.settledPage }.drop(1).collect { if (it != latest) onSelect(pages[it].id) } }
    SegmentedPager(
        pages,
        pager,
        Modifier.fillMaxSize().padding(top = 8.dp),
        label = {
            AppIcon(it.icon, null, size = 18.dp)
            Text(it.title, maxLines = 1, overflow = TextOverflow.Ellipsis)
        },
    ) { page(it.id) }
}
