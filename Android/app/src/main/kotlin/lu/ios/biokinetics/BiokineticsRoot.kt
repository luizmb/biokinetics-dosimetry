package lu.ios.biokinetics

import android.graphics.Color
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.LocalActivity
import androidx.activity.compose.PredictiveBackHandler
import androidx.activity.enableEdgeToEdge
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedContentTransitionScope.SlideDirection
import androidx.compose.animation.ExperimentalAnimationApi
import androidx.compose.animation.core.SeekableTransitionState
import androidx.compose.animation.core.animate
import androidx.compose.animation.core.rememberTransition
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.launch
import lu.ios.biokinetics.calculator.CalculatorScreen
import lu.ios.biokinetics.editor.EditorScreen
import lu.ios.biokinetics.home.HomeScreen
import lu.ios.biokinetics.shared.BiokineticsApp
import lu.ios.biokinetics.shared.ShellAction
import lu.ios.biokinetics.shared.ShellState
import lu.ios.vitral.Finish
import lu.ios.vitral.Finish.Sheen
import lu.ios.vitral.VitralTheme
import org.swiftrex.compose.StoreConnection
import org.swiftrex.compose.rememberViewStore

/** The whole app: the open screens, in the appearance the shared state says. */
@Composable
fun BiokineticsRoot(app: BiokineticsApp) = key(app) {
    val shell = rememberViewStore { StoreConnection<ShellState, ShellAction>(app.shellStore(), { ShellState.wrapMemoryAddressUnsafe(it) }) { it.`$memoryAddress`() } }
    val isDark by shell.select { it.isDark }
    val screens by shell.select { it.screens.asList() }

    val activity = LocalActivity.current as? ComponentActivity
    LaunchedEffect(isDark) {
        val bars = SystemBarStyle.auto(Color.TRANSPARENT, Color.TRANSPARENT) { isDark }
        activity?.enableEdgeToEdge(bars, bars)
    }
    // Buttons are clear glass under Aqua's gloss and glow; the main action keeps the accent.
    VitralTheme(isDark, controlFinish = Finish.glass().withSheen(Sheen.aqua(0.25f))) {
        val back = { shell.dispatch(ShellAction.back()) }
        ScreenStack(screens, back) { screen ->
            when (screen) {
                "editor" -> EditorScreen(app, back)
                "calculator" -> CalculatorScreen(app, back)
                else -> HomeScreen(app)
            }
        }
    }
}

/** Shows the last of [screens], or the first screen when there are none. Android's back gesture draws the one below as it goes. */
@Composable
private fun ScreenStack(screens: List<String>, onBack: () -> Unit, screen: @Composable (String?) -> Unit) {
    val shown = remember { SeekableTransitionState(screens) }
    val scope = rememberCoroutineScope()
    val saved = rememberSaveableStateHolder()

    LaunchedEffect(screens) {
        shown.animateTo(screens)
        saved.forget(screens.size)
    }
    PredictiveBackHandler(enabled = screens.isNotEmpty()) { gesture ->
        try {
            gesture.collect { shown.seekTo(it.progress, screens.dropLast(1)) }
            onBack()
        } catch (cancelled: CancellationException) {
            scope.launch {
                animate(shown.fraction, 0f) { fraction, _ -> launch { if (fraction > 0) shown.seekTo(fraction) else shown.snapTo(screens) } }
            }
            throw cancelled
        }
    }
    rememberTransition(shown, "screens").AnimatedContent(
        transitionSpec = {
            if (targetState.size >= initialState.size) {
                slideIntoContainer(SlideDirection.Start) togetherWith (slideOutOfContainer(SlideDirection.Start) { it / 4 } + fadeOut())
            } else {
                (slideIntoContainer(SlideDirection.End) { it / 4 } + fadeIn()) togetherWith slideOutOfContainer(SlideDirection.End) using null
            }.apply { targetContentZIndex = targetState.size.toFloat() }
        },
    ) { stack ->
        saved.SaveableStateProvider(stack.size) { screen(stack.lastOrNull()) }
    }
}

/** A screen that was left starts afresh when it's opened again. */
private fun androidx.compose.runtime.saveable.SaveableStateHolder.forget(depth: Int) = (depth + 1..depth + 2).forEach(::removeState)
