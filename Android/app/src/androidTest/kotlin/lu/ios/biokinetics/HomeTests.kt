package lu.ios.biokinetics

import android.app.Activity
import android.app.Instrumentation
import android.content.Intent
import android.content.IntentFilter
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollToNodeAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.performTextReplacement
import androidx.core.content.FileProvider
import androidx.test.platform.app.InstrumentationRegistry
import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class HomeTests : AppTest() {
    private fun find(name: String) = node(hasScrollToNodeAction()).performScrollToNode(hasText(name))

    @Test
    fun aNewModelIsNamedOpenedAndKept() {
        tap(hasText(string(R.string.home_new)))
        waitFor(field)
        node(field).performTextReplacement("A model of mine")
        tap(hasText(string(R.string.common_create)))
        waitFor(hasContentDescription(string(R.string.common_inspector)))
        assertTrue(exists(hasText("A model of mine")))
        waitForNoKeyboard()
        back()
        waitFor(hasContentDescription(string(R.string.home_about)))
        find("A model of mine")
    }

    @Test
    fun aModelIsDuplicatedAndItsCopyDeleted() {
        val name = "2-Compartment PK (IV Bolus)"
        val copy = compose.activity.getString(R.string.home_copy_of, name)
        open(name, R.string.common_duplicate)
        find(copy)
        open(copy, R.string.common_delete)
        compose.waitUntil(5_000) { !exists(hasText(copy)) }
    }

    @Test
    fun backClosesTheCredits() {
        tap(R.string.home_about)
        waitFor(hasText(string(R.string.credits_title)))
        back()
        compose.waitUntil(3_000) { !exists(hasText(string(R.string.credits_title))) }
    }

    @Test
    fun aRateMatrixIsImportedFromAFile() {
        val file = File(compose.activity.cacheDir, "results/Imported.csv").apply { parentFile?.mkdirs(); writeText("from,Lungs,Blood\nLungs,0,0.5\nBlood,0,0\n") }
        val uri = FileProvider.getUriForFile(compose.activity, "${compose.activity.packageName}.files", file)
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val filter = IntentFilter(Intent.ACTION_OPEN_DOCUMENT).apply { addDataType("*/*"); addCategory(Intent.CATEGORY_OPENABLE) }
        val picker = instrumentation.addMonitor(filter, Instrumentation.ActivityResult(Activity.RESULT_OK, Intent().setData(uri)), true)
        tap(R.string.home_import_model)
        compose.waitUntil(5_000) { picker.hits > 0 }
        instrumentation.removeMonitor(picker)
        compose.waitForIdle()
        find(string(R.string.home_imported_csv_model))
        assertEquals(1, picker.hits)
    }
}
