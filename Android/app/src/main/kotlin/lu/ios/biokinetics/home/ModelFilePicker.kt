package lu.ios.biokinetics.home

import android.content.ContentResolver
import android.net.Uri
import android.provider.OpenableColumns
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts.OpenDocument
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import java.io.IOException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import lu.ios.biokinetics.shared.HomeAction

/** Android's own file picker, while [isOpen], for a model to import: IPEN's XML, this app's JSON or a CSV of rates. */
@Composable
fun ModelFilePicker(isOpen: Boolean, dispatch: (HomeAction) -> Unit) {
    val resolver = LocalContext.current.contentResolver
    val scope = rememberCoroutineScope()
    // The picker is another app's screen: it stays open while this one is made again.
    var isShown by rememberSaveable { mutableStateOf(false) }
    val picker = rememberLauncherForActivityResult(OpenDocument()) { uri ->
        isShown = false
        dispatch(HomeAction.closeFilePicker())
        if (uri != null) scope.launch(Dispatchers.Main) { resolver.read(uri)?.let { (name, content) -> dispatch(HomeAction.importFile(name, content)) } }
    }
    LaunchedEffect(isOpen) {
        if (isOpen && !isShown) {
            isShown = true
            picker.launch(TYPES)
        }
    }
}

/** Few file managers know what a CSV or an XML is, so they are offered by every name they go by. */
private val TYPES = arrayOf(
    "application/json", "text/json", "application/xml", "text/xml", "text/csv", "text/comma-separated-values", "application/csv",
    "text/plain", "application/octet-stream",
)

private suspend fun ContentResolver.read(uri: Uri): Pair<String, ByteArray>? = withContext(Dispatchers.IO) {
    try {
        val name = query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { if (it.moveToFirst()) it.getString(0) else null }
        openInputStream(uri)?.use { (name ?: uri.lastPathSegment.orEmpty()) to it.readBytes() }
    } catch (_: IOException) {
        null
    } catch (_: SecurityException) {
        null
    }
}
