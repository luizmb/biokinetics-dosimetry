package lu.ios.biokinetics.home

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.calculateEndPadding
import androidx.compose.foundation.layout.calculateStartPadding
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.background
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import lu.ios.biokinetics.R
import lu.ios.biokinetics.shared.BiokineticsApp
import lu.ios.biokinetics.shared.HomeAction
import lu.ios.biokinetics.shared.HomeCard
import lu.ios.biokinetics.shared.HomeState
import lu.ios.biokinetics.ui.AppIcon
import lu.ios.biokinetics.ui.Tint
import lu.ios.biokinetics.ui.orNull
import lu.ios.vitral.ActionBar
import lu.ios.vitral.ActionBarButton
import lu.ios.vitral.AddCard
import lu.ios.vitral.Backdrop
import lu.ios.vitral.BackdropStyle
import lu.ios.vitral.Banner
import lu.ios.vitral.BannerStyle
import lu.ios.vitral.ButtonSize
import lu.ios.vitral.GlassIconButton
import lu.ios.vitral.GlassPanel
import lu.ios.vitral.GlassScene
import lu.ios.vitral.Hairline
import lu.ios.vitral.PrimaryButton
import lu.ios.vitral.SecondaryButton
import lu.ios.vitral.Stat
import lu.ios.vitral.SwatchStack
import lu.ios.vitral.VitralTheme
import lu.ios.vitral.edgeFade
import org.swiftrex.compose.StoreConnection
import org.swiftrex.compose.rememberViewStore

/** The person's models. */
@Composable
fun HomeScreen(app: BiokineticsApp) {
    val store = rememberViewStore(app) { StoreConnection<HomeState, HomeAction>(app.homeStore(), { HomeState.wrapMemoryAddressUnsafe(it) }) { it.`$memoryAddress`() } }
    val cards by store.select { it.cards.asList() }
    val isLoading by store.select { it.isLoading }
    val isCompact by store.select { it.isCompact }
    val importError by store.select { it.importError.orNull() }
    val isSaveFailed by store.select { it.isSaveFailed }
    val isLoadFailed by store.select { it.isLoadFailed }
    val unreadable by store.select { it.unreadableText.orNull() }
    val isPickerOpen by store.select { it.isFilePickerOpen }
    val isCreationOpen by store.select { it.isCreationOpen }
    val isCreditsOpen by store.select { it.isCreditsOpen }

    // The editor's graph paper, fixed while the cards scroll over it: the glass has lines to bend, and Home and the
    // editor share a look.
    GlassScene(backdrop = { Backdrop(BackdropStyle.Grid(), Modifier.fillMaxSize()) }, Modifier.fillMaxSize()) {
        Models(cards, isLoading, isCompact, isSaveFailed, isLoadFailed, unreadable, importError, store::dispatch)
        TopBar(store::dispatch)
    }
    ModelFilePicker(isPickerOpen, store::dispatch)
    if (isCreationOpen) NewModelSheet(store)
    if (isCreditsOpen) CreditsSheet(isCompact) { store.dispatch(HomeAction.closeCredits()) }
}

@Composable
private fun TopBar(dispatch: (HomeAction) -> Unit) = Row(
    Modifier.fillMaxWidth().windowInsetsPadding(WindowInsets.safeDrawing).padding(horizontal = 16.dp, vertical = 8.dp),
    Arrangement.spacedBy(12.dp),
    Alignment.CenterVertically,
) {
    GlassIconButton({ dispatch(HomeAction.openCredits()) }) { AppIcon(R.drawable.ic_info, stringResource(R.string.home_about)) }
    Spacer(Modifier.weight(1f))
    GlassIconButton({ dispatch(HomeAction.openFilePicker()) }) { AppIcon(R.drawable.ic_upload_file, stringResource(R.string.home_import_model)) }
    PrimaryButton({ dispatch(HomeAction.openCreation()) }, size = ButtonSize.Medium) {
        AppIcon(R.drawable.ic_add, null)
        Text(stringResource(R.string.home_new))
    }
}

@Composable
private fun Models(cards: List<HomeCard>, isLoading: Boolean, isCompact: Boolean, isSaveFailed: Boolean, isLoadFailed: Boolean, unreadable: String?, importError: String?, dispatch: (HomeAction) -> Unit) {
    val insets = WindowInsets.safeDrawing.asPaddingValues()
    val direction = LocalLayoutDirection.current
    val side = if (isCompact) 16.dp else 36.dp
    val spacing = if (isCompact) 14.dp else 20.dp
    LazyVerticalGrid(
        // On a wide screen as many as fit; cards of different heights start level.
        columns = if (isCompact) GridCells.Fixed(1) else GridCells.Adaptive(320.dp),
        modifier = Modifier.fillMaxSize().edgeFade(top = insets.calculateTopPadding() + 64.dp),
        contentPadding = PaddingValues(
            start = insets.calculateStartPadding(direction) + side,
            top = insets.calculateTopPadding() + 64.dp,
            end = insets.calculateEndPadding(direction) + side,
            bottom = insets.calculateBottomPadding() + 48.dp,
        ),
        verticalArrangement = Arrangement.spacedBy(spacing),
        horizontalArrangement = Arrangement.spacedBy(spacing),
    ) {
        item("title", { GridItemSpan(maxLineSpan) }) {
            Column(Modifier.padding(top = 8.dp)) {
                Text(stringResource(R.string.home_title), Modifier.semantics { heading() }, style = VitralTheme.typography.title.copy(fontSize = 34.sp, lineHeight = 41.sp, fontWeight = FontWeight.Bold))
                Text(stringResource(R.string.home_subtitle), style = VitralTheme.typography.subtitle, color = VitralTheme.colors.inkMuted)
            }
        }
        if (isSaveFailed) {
            item("save-failed", { GridItemSpan(maxLineSpan) }) {
                Banner(
                    BannerStyle.Error,
                    Modifier.animateItem(),
                    trailing = { SecondaryButton({ dispatch(HomeAction.retrySaving()) }, size = ButtonSize.Small) { Text(stringResource(R.string.common_try_again)) } },
                ) { Text(stringResource(R.string.home_save_failed)) }
            }
        }
        if (isLoadFailed) {
            item("load-failed", { GridItemSpan(maxLineSpan) }) {
                Banner(
                    BannerStyle.Error,
                    Modifier.animateItem(),
                    trailing = { SecondaryButton({ dispatch(HomeAction.retryLoading()) }, size = ButtonSize.Small) { Text(stringResource(R.string.common_try_again)) } },
                ) { Text(stringResource(R.string.home_load_failed)) }
            }
        }
        unreadable?.let { message ->
            item("unreadable", { GridItemSpan(maxLineSpan) }) {
                Banner(
                    BannerStyle.Warning,
                    Modifier.animateItem(),
                    trailing = { SecondaryButton({ dispatch(HomeAction.retryLoading()) }, size = ButtonSize.Small) { Text(stringResource(R.string.common_try_again)) } },
                ) { Text(message) }
            }
        }
        importError?.let { message ->
            item("error", { GridItemSpan(maxLineSpan) }) { Banner(BannerStyle.Error, Modifier.animateItem()) { Text(message) } }
        }
        item("new") {
            AddCard(
                { dispatch(HomeAction.openCreation()) },
                Modifier.heightIn(min = if (isCompact && cards.isEmpty()) 220.dp else 132.dp),
                icon = { AppIcon(R.drawable.ic_add, null, size = 26.dp) },
            ) { Text(stringResource(R.string.home_new_blank_model), style = VitralTheme.typography.title) }
        }
        if (isLoading) {
            item("loading") { Loading() }
        } else {
            items(cards, HomeCard::getId) { ModelCard(it, isCompact, dispatch, Modifier.animateItem()) }
        }
    }
}

@Composable
private fun Loading() = Column(
    Modifier.fillMaxWidth().padding(vertical = 40.dp),
    Arrangement.spacedBy(12.dp),
    Alignment.CenterHorizontally,
) {
    CircularProgressIndicator(color = VitralTheme.accent.base)
    Text(stringResource(R.string.home_loading_documents), color = VitralTheme.colors.inkMuted)
}

@Composable
private fun ModelCard(card: HomeCard, isCompact: Boolean, dispatch: (HomeAction) -> Unit, modifier: Modifier) {
    val isDark = VitralTheme.colors.isDark
    val side = if (isCompact) 12.dp else 16.dp
    GlassPanel(modifier, shape = RoundedCornerShape(if (isCompact) 22.dp else 20.dp), contentPadding = PaddingValues()) {
        Row(
            Modifier.fillMaxWidth().heightIn(min = 44.dp).padding(start = side, top = if (isCompact) 10.dp else 14.dp, end = side),
            Arrangement.SpaceBetween,
            Alignment.CenterVertically,
        ) {
            SwatchStack(card.hues.map { Tint.indicator(it, isDark) })
            card.halfLifeText.orNull()?.let { HalfLife(it) }
        }
        Column(Modifier.padding(horizontal = side, vertical = 10.dp), Arrangement.spacedBy(4.dp)) {
            Text(card.name, Modifier.semantics { heading() }, style = VitralTheme.typography.title)
            if (card.summary.isNotEmpty()) {
                Text(
                    card.summary,
                    style = VitralTheme.typography.detail,
                    color = VitralTheme.colors.inkMuted,
                    maxLines = if (isCompact) Int.MAX_VALUE else 4,
                    overflow = TextOverflow.Ellipsis,
                )
            }
            Row(Modifier.padding(top = 7.dp), Arrangement.spacedBy(16.dp)) {
                Stat(card.compartmentCountText, icon = { AppIcon(R.drawable.ic_layers, null, size = 16.dp) }) { Text(card.compartmentCountText) }
                Stat(card.connectionCountText, icon = { AppIcon(R.drawable.ic_call_split, null, size = 16.dp) }) { Text(card.connectionCountText) }
            }
        }
        Hairline()
        ActionBar {
            ActionBarButton({ dispatch(HomeAction.edit(card)) }, { AppIcon(R.drawable.ic_edit, null) }) { Action(stringResource(R.string.common_edit)) }
            ActionBarButton({ dispatch(HomeAction.calculate(card)) }, { AppIcon(R.drawable.ic_vital_signs, null) }) { Action(stringResource(R.string.calc_calculate)) }
            ActionBarButton({ dispatch(HomeAction.duplicate(card)) }, { AppIcon(R.drawable.ic_content_copy, stringResource(R.string.common_duplicate)) })
            ActionBarButton({ dispatch(HomeAction.delete(card)) }, { AppIcon(R.drawable.ic_delete, stringResource(R.string.common_delete)) }, destructive = true)
        }
    }
}

@Composable
private fun Action(text: String) = Text(text, maxLines = 1, overflow = TextOverflow.Ellipsis)

/** A quiet capsule: glass on glass muddies both. */
@Composable
private fun HalfLife(text: String) = Text(
    text,
    Modifier.background(VitralTheme.colors.neutralSurface, CircleShape).padding(horizontal = 11.dp, vertical = 4.dp),
    style = VitralTheme.typography.controlSmall,
    color = VitralTheme.colors.inkMuted,
)
