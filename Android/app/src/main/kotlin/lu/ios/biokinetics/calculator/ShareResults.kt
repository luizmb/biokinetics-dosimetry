package lu.ios.biokinetics.calculator

import android.content.ClipData
import android.content.Context
import android.content.Intent
import androidx.compose.foundation.layout.Box
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.core.content.FileProvider
import java.io.File
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import lu.ios.biokinetics.R
import lu.ios.biokinetics.ui.AppIcon
import lu.ios.biokinetics.ui.orNull
import lu.ios.vitral.GlassIconButton
import lu.ios.vitral.MenuItem
import lu.ios.vitral.VitralMenu

/** Shares the results with another app, as a spreadsheet or a printed report. */
@Composable
fun ShareResults(store: CalculatorStore) {
    var isOpen by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()
    val context = LocalContext.current

    fun share(extension: String, type: String, content: () -> ByteArray?) {
        isOpen = false
        val name = store.state.exportName
        scope.launch(Dispatchers.Main) {
            withContext(Dispatchers.IO) { content()?.let { context.keepForSharing("$name.$extension", it) } }?.let { context.share(it, type) }
        }
    }

    Box {
        GlassIconButton({ isOpen = true }) { AppIcon(R.drawable.ic_share, stringResource(R.string.common_share)) }
        VitralMenu(isOpen, { isOpen = false }) {
            MenuItem(
                stringResource(R.string.calc_export_csv),
                { store.state.let { state -> share("csv", "text/csv") { state.csv().takeIf { it.isNotEmpty() } } } },
                leadingIcon = { AppIcon(R.drawable.ic_table_rows, null) },
            )
            MenuItem(
                stringResource(R.string.calc_export_pdf),
                { store.state.let { state -> share("pdf", "application/pdf") { state.report().orNull()?.let(::printed) } } },
                leadingIcon = { AppIcon(R.drawable.ic_picture_as_pdf, null) },
            )
        }
    }
}

/** Writes [content] where other apps can be let in to read it, in place of what was shared before. */
private fun Context.keepForSharing(name: String, content: ByteArray): File {
    val folder = File(cacheDir, "results").apply { deleteRecursively(); mkdirs() }
    return File(folder, name.replace(Regex("[/\\\\:\\u0000]"), "-")).apply { writeBytes(content) }
}

private fun Context.share(file: File, type: String) {
    val uri = FileProvider.getUriForFile(this, "$packageName.files", file)
    val send = Intent(Intent.ACTION_SEND)
        .setType(type)
        .putExtra(Intent.EXTRA_STREAM, uri)
        .putExtra(Intent.EXTRA_TITLE, file.name)
        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    send.clipData = ClipData.newRawUri(file.name, uri) // so that the chooser may preview it too
    startActivity(Intent.createChooser(send, file.name))
}
