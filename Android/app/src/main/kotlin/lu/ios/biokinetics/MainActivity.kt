package lu.ios.biokinetics

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge

class MainActivity : ComponentActivity() {
    private val session get() = (application as BiokineticsApplication).session

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        session.adopt(resources.configuration)
        session.reopen(savedInstanceState?.getString(SCREENS))
        setContent { BiokineticsRoot(session.app) }
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putString(SCREENS, session.openScreens())
    }

    override fun onStop() {
        super.onStop()
        if (!isChangingConfigurations) session.save()
    }

    private companion object {
        const val SCREENS = "screens"
    }
}
