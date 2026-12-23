package lu.ios.biokinetics

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.TouchInjectionScope
import androidx.compose.ui.test.assertIsNotFocused
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performImeAction
import androidx.compose.ui.test.performTextReplacement
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.performScrollTo
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class EditorTests : AppTest() {
    private val back get() = hasContentDescription(string(R.string.common_back))

    /** A compartment on the canvas, not its row in the list, which opens to the same name. */
    private fun compartment(name: String) = hasText(name) and SemanticsMatcher.expectValue(SemanticsProperties.Role, Role.Button)

    /** Where its middle is, also when that's off the screen. */
    private fun center(name: String) = nodes(compartment(name)).first().layoutInfo.coordinates.let { it.localToRoot(Offset(it.size.width / 2f, it.size.height / 2f)) }
    private val density get() = compose.density.density

    private fun canvas(gesture: TouchInjectionScope.() -> Unit) {
        node(isRoot()).performTouchInput(gesture)
        compose.waitForIdle()
    }

    /** The middle of the arrow between two compartments. */
    private fun tapArrow(from: String, to: String) {
        val middle = (center(from) + center(to)) / 2f
        canvas { down(middle); up() }
    }

    @Test
    fun aNumberGoesBackToTheLastGoodOneWhenItsFieldIsLeft() {
        editCopy("1-Compartment Oral PK")
        tapArrow("GI Tract", "Central")
        tap(R.string.common_inspector)
        node(field).performScrollTo().performTextReplacement("0.25")
        node(field).performTextReplacement("0.25x")
        waitFor(field and hasText("0.25x"))
        node(field).performImeAction()
        waitFor(field and hasText("0.25"))
        node(field).assertIsNotFocused()
    }

    @Test
    fun aNumberIsForgottenWhenSomethingElseIsPickedWhileItIsTyped() {
        editCopy("1-Compartment Oral PK")
        tapArrow("Central", "Clearance")
        tap(R.string.common_inspector)
        node(field).performScrollTo().performTextReplacement("7x")
        waitFor(field and hasText("7x"))
        // The keyboard first, then the panel.
        repeat(3) { if (exists(field)) back() }
        val at = center("Central")
        canvas { down(at); up() }
        tapArrow("Central", "Clearance")
        tap(R.string.common_inspector)
        waitFor(field)
        assertTrue(!exists(field and hasText("7x")))
    }

    @Test
    fun aFingerDragsOneCompartmentAndLeavesTheOthers() {
        open("2-Compartment PK (IV Bolus)", R.string.common_edit)
        val names = nodes(SemanticsMatcher.expectValue(SemanticsProperties.Role, Role.Button) and SemanticsMatcher.keyIsDefined(SemanticsProperties.Selected))
            .map { it.config[SemanticsProperties.Text].first().text }
        val (moved, still) = names
        val before = center(moved)
        val other = center(still)
        val by = Offset(40f, 60f) * density
        canvas { down(before); repeat(10) { moveBy(by / 10f) }; up() }
        assertTrue("${center(moved) - before} for $by", center(moved) isAbout before + by)
        assertTrue(center(still) isAbout other)
    }

    @Test
    fun aTapPicksACompartment() {
        open("1-Compartment Oral PK", R.string.common_edit)
        val at = center("Clearance")
        canvas { down(at); up() }
        node(compartment("Clearance")).assertIsSelected()
    }

    @Test
    fun theCanvasFollowsFingersAndGoesBackOnADoubleTap() {
        open("1-Compartment Oral PK", R.string.common_edit)
        val start = center("GI Tract")
        val low = bounds(isRoot()).let { Offset(it.width * 0.45f, it.height * 0.85f) }
        val by = Offset(30f, -50f) * density
        canvas { down(low); repeat(10) { moveBy(by / 10f) }; up() }
        assertTrue("${center("GI Tract") - start} for $by", center("GI Tract") isAbout start + by)

        val middle = bounds(isRoot()).center
        val span = Offset(40f, 0f) * density
        val gap = center("Clearance") - center("GI Tract")
        canvas {
            down(0, low - span)
            down(1, low + span)
            repeat(10) { updatePointerBy(0, -span / 20f); updatePointerBy(1, span / 20f); move() }
            up(0)
            up(1)
        }
        val wider = center("Clearance") - center("GI Tract")
        assertEquals(1.5f, wider.getDistance() / gap.getDistance(), 0.02f)
        // What was between the fingers stays there.
        assertTrue(low.y > middle.y && center("GI Tract").y < start.y)

        canvas { down(low); up(); advanceEventTime(80); down(low); up() }
        assertTrue("${center("GI Tract")} and $start", center("GI Tract") isAbout start)
    }

    @Test
    fun aTransferCanBeGivenItsReverse() {
        editCopy("1-Compartment Oral PK")
        tapArrow("GI Tract", "Central")
        tap(R.string.common_inspector)
        tap(hasText(string(R.string.editor_relationships)))
        node(hasText(string(R.string.editor_add_reverse_transfer))).performScrollTo().performClick()
        waitFor(hasText(string(R.string.editor_new_transfer)))
        node(hasText(string(R.string.editor_add_transfer))).performScrollTo().performClick()
        waitFor(hasText("K3"))
        assertTrue(exists(hasText("Central → GI Tract")))
    }

    @Test
    fun backClosesThePanelThenTheEditor() {
        open("1-Compartment Oral PK", R.string.common_edit)
        tap(R.string.common_model)
        waitFor(hasText(string(R.string.common_document)))
        back()
        compose.waitUntil(3_000) { !exists(hasText(string(R.string.common_document))) }
        assertTrue(exists(back))
        back()
        waitFor(hasContentDescription(string(R.string.home_about)))
    }

    @Test
    fun aNewActivityFindsTheEditorAsItWas() {
        open("1-Compartment Oral PK", R.string.common_edit)
        val at = center("Central")
        canvas { down(at); up() }
        compose.activityRule.scenario.recreate()
        waitFor(compartment("Central"))
        node(compartment("Central")).assertIsSelected()
    }
}
