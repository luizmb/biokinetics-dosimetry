package lu.ios.biokinetics

import android.os.ParcelFileDescriptor
import android.view.KeyEvent
import androidx.annotation.StringRes
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.ComposeTimeoutException
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollToNodeAction
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.performSemanticsAction
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.After
import org.junit.Before
import org.junit.Rule

/** The whole app on a device, its Swift half included. Each test starts at Home; one that changes a model does it to a copy. */
abstract class AppTest {
    @get:Rule val compose = createAndroidComposeRule<MainActivity>()

    @Before
    fun startAtHome() = compose.waitUntil(15_000) { exists(hasText(string(R.string.common_edit))) }

    @After
    fun returnHome() {
        repeat(6) { if (!exists(hasContentDescription(string(R.string.home_about)))) back() }
    }

    fun string(@StringRes id: Int): String = compose.activity.getString(id)
    fun nodes(matcher: SemanticsMatcher) = compose.onAllNodes(matcher).fetchSemanticsNodes()
    fun exists(matcher: SemanticsMatcher) = nodes(matcher).isNotEmpty()
    fun node(matcher: SemanticsMatcher): SemanticsNodeInteraction = compose.onAllNodes(matcher).onFirst()
    fun bounds(matcher: SemanticsMatcher): Rect = nodes(matcher).first().boundsInRoot
    fun waitFor(matcher: SemanticsMatcher, millis: Long = 5_000) = waitUntil(matcher.description, millis) { exists(matcher) }

    /** Says what was on the screen when it gives up. */
    fun waitUntil(what: String, millis: Long = 5_000, condition: () -> Boolean) = try {
        compose.waitUntil(millis, condition)
    } catch (timeout: ComposeTimeoutException) {
        throw AssertionError("No $what. On the screen: ${texts()}", timeout)
    }

    private fun texts() = nodes(SemanticsMatcher.keyIsDefined(SemanticsProperties.Text)).flatMap { it.config[SemanticsProperties.Text] }.joinToString(" | ") { it.text.take(40) }

    fun tap(matcher: SemanticsMatcher) {
        waitFor(matcher)
        node(matcher).performClick()
        compose.waitForIdle()
    }

    fun tap(@StringRes id: Int) = tap(hasText(string(id)) or hasContentDescription(string(id)))

    /** The phone's own Back button: a dialog gets it before the screen under it. */
    fun back() {
        InstrumentationRegistry.getInstrumentation().sendKeyDownUpSync(KeyEvent.KEYCODE_BACK)
        compose.waitForIdle()
    }

    /** Until the keyboard has gone: while it's closing, it still takes the next Back. */
    fun waitForNoKeyboard() = waitUntil("end of the keyboard") {
        val shell = InstrumentationRegistry.getInstrumentation().uiAutomation.executeShellCommand("dumpsys input_method")
        ParcelFileDescriptor.AutoCloseInputStream(shell).bufferedReader().use { "mInputShown=false" in it.readText() }
    }

    /** Taps the button that says [action] on the card of [model]. */
    fun open(model: String, @StringRes action: Int) {
        val list = node(hasScrollToNodeAction())
        list.performScrollToNode(hasText(model))
        val buttons = compose.onAllNodes(hasText(string(action)) or hasContentDescription(string(action)))
        // Its buttons are under it, maybe still off the screen.
        fun button(): Int? = nodes(hasText(model)).firstOrNull()?.boundsInRoot?.let { title ->
            buttons.fetchSemanticsNodes().withIndex().filter { it.value.boundsInRoot.top > title.top && it.value.boundsInRoot.right > title.left }
                .minByOrNull { (it.value.boundsInRoot.center - title.bottomLeft).getDistance() }?.index
        }
        repeat(6) {
            if (button() == null) list.performSemanticsAction(SemanticsActions.ScrollBy) { it(0f, 60 * compose.density.density) }
            compose.waitForIdle()
        }
        val index = checkNotNull(button()) { "No ${string(action)} on the card of $model" }
        buttons[index].performClick()
        compose.waitForIdle()
    }

    /** Opens the editor on a copy of [model], for tests that change it. */
    fun editCopy(model: String) {
        open(model, R.string.common_duplicate)
        open(compose.activity.getString(R.string.home_copy_of, model), R.string.common_edit)
    }

    val field = hasSetTextAction()
}

infix fun Offset.isAbout(other: Offset) = (this - other).getDistance() < 3f
