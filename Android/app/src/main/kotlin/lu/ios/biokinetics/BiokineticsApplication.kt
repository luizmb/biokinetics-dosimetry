package lu.ios.biokinetics

import android.app.Application

class BiokineticsApplication : Application() {
    /** The app's store lives here, not in an activity: Android makes that one again on every rotation. */
    lateinit var session: Session
        private set

    override fun onCreate() {
        super.onCreate()
        session = Session(this)
    }
}
