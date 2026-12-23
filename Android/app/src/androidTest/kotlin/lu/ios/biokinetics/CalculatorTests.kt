package lu.ios.biokinetics

import android.app.Activity
import android.app.Instrumentation
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.test.platform.app.InstrumentationRegistry
import java.io.File
import kotlin.math.abs
import kotlin.math.exp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class CalculatorTests : AppTest() {
    private fun calculate(method: String) {
        tap(hasText(string(R.string.calc_parameters)))
        node(hasText(method)).performScrollTo().performClick()
        compose.waitForIdle()
        tap(hasText(string(R.string.calc_calculate), substring = true))
        tap(hasText(string(R.string.calc_report)))
    }

    /** What a drug swallowed at 0 leaves in the blood after [hours], taken in at 2/h and cleared at 1/h. */
    private fun central(hours: Double) = 2 * (exp(-hours) - exp(-2 * hours))

    /** A number in the table no further from [value] than a [part] of it. */
    private fun isAbout(value: Double, part: Double = 1e-6) = SemanticsMatcher("about $value") { node ->
        node.config.getOrNull(SemanticsProperties.Text)?.any { text -> text.text.toDoubleOrNull()?.let { abs(it - value) < value * part } == true } == true
    }

    @Test
    fun everyMethodGivesTheExactAnswer() {
        open("1-Compartment Oral PK", R.string.calc_calculate)
        // Runge-Kutta 4 starts with steps of 0.01 days, a fifth of an hour here.
        listOf("Birchall" to 1e-6, "Runge-Kutta 4" to 1e-3, "Runge-Kutta 45" to 1e-6).forEach { (method, part) ->
            calculate(method)
            waitFor(isAbout(central(1.0), part), 10_000)
            assertTrue(method, exists(isAbout(central(2.0), part)))
            tap(hasText(string(R.string.calc_parameters)))
        }
    }

    /** Stands in for Android's list of apps to share with. */
    private fun shared(item: Int): File {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val chooser = instrumentation.addMonitor(IntentFilter(Intent.ACTION_CHOOSER), Instrumentation.ActivityResult(Activity.RESULT_OK, null), true)
        tap(R.string.common_share)
        tap(hasText(string(item)))
        compose.waitUntil(10_000) { chooser.hits > 0 }
        instrumentation.removeMonitor(chooser)
        return checkNotNull(File(compose.activity.cacheDir, "results").listFiles()).single()
    }

    @Test
    fun theResultsAreSharedAsASpreadsheetAndAsAPrintedReport() {
        open("1-Compartment Oral PK", R.string.calc_calculate)
        calculate("Birchall")
        waitFor(isAbout(central(1.0)), 10_000)

        val lines = shared(R.string.calc_export_csv).readLines()
        assertTrue(lines.first(), "Central" in lines.first())
        assertTrue("${lines.size} lines", lines.size > 10)

        val pdf = shared(R.string.calc_export_pdf)
        PdfRenderer(ParcelFileDescriptor.open(pdf, ParcelFileDescriptor.MODE_READ_ONLY)).use { document ->
            assertTrue(document.pageCount > 0)
            document.openPage(0).use { page ->
                assertEquals(595, page.width)
                val picture = Bitmap.createBitmap(page.width * 2, page.height * 2, Bitmap.Config.ARGB_8888).apply { eraseColor(Color.WHITE) }
                page.render(picture, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                File(compose.activity.filesDir, "report.png").outputStream().use { picture.compress(Bitmap.CompressFormat.PNG, 100, it) }
            }
        }
    }
}
