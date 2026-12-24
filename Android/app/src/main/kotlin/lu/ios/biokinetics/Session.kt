package lu.ios.biokinetics

import android.content.Context
import android.content.res.Configuration
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import lu.ios.biokinetics.shared.BiokineticsApp
import lu.ios.biokinetics.shared.ScreenTraits
import org.swiftrex.compose.KotlinSource

/** The running app, and what Android tells it: the screen's traits, the language, and when it leaves the screen. */
class Session(private val context: Context) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val traits = MutableStateFlow(context.resources.configuration.traits())
    private var language = context.resources.configuration.language()
    private var hasReopened = false

    /** The shared app. Another one after the language changes, carrying on from where the last one was. */
    var app: BiokineticsApp by mutableStateOf(BiokineticsApp.init(documents(), language, texts(), traits.value, traitsHandle()))
        private set

    /** Follows the activity's [configuration]: dark or light, how much room there is, and in which language. */
    fun adopt(configuration: Configuration) {
        traits.value = configuration.traits()
        val language = configuration.language()
        if (language != this.language) {
            this.language = language
            app = app.speaking(language, documents(), texts(), traitsHandle())
        }
    }

    /** The screens to open again if Android ends the app. */
    fun openScreens(): String = app.openScreens()

    /** Opens [screens] in an app that Android ended; not in one that only lost its activity, which has them open. */
    fun reopen(screens: String?) {
        if (!hasReopened && !screens.isNullOrEmpty()) app.reopen(screens)
        hasReopened = true
    }

    fun save() = app.save()

    private fun traitsHandle() = KotlinSource(scope, traits) { it.`$memoryAddress`() }.handle()
    private fun documents() = context.filesDir.path
    private fun texts() = context.assets.open("texts.json").use { it.readBytes() }
}

private fun Configuration.language() = locales[0].toLanguageTag()

private fun Configuration.traits() = ScreenTraits.init(
    uiMode and Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES,
    screenWidthDp < 600,
    screenHeightDp < 480,
)
