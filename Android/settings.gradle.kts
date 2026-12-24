pluginManagement {
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}
dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }
}
rootProject.name = "biokinetics-android"
include(":app", ":shared")

// Vitral and SwiftRex's Kotlin halves come from the checkouts the Swift packages are already pinned to
// (`swift package resolve` in App and in Android/swift). `vitral.dir` and `swiftrex.dir` point elsewhere, for working on them.
fun checkout(property: String, path: String): File = file(providers.gradleProperty(property).getOrElse(path)).also {
    providers.of(Writable::class) { parameters.folder.set(it.resolve("Android").path) }.get()
}

/**
 * SwiftPM makes a checkout read-only when it updates it, with what an earlier build left there, and Gradle then stops without
 * a word because it can't open its own locks. A value source, so that the files looked at don't count as the build's inputs.
 */
abstract class Writable : ValueSource<Boolean, Writable.Parameters> {
    interface Parameters : ValueSourceParameters {
        val folder: Property<String>
    }

    override fun obtain(): Boolean = File(parameters.folder.get()).walk().filterNot { it.canWrite() }.fold(true) { all, file -> file.setWritable(true) && all }
}

includeBuild(checkout("vitral.dir", "../App/.build/checkouts/Vitral").resolve("Android")) {
    dependencySubstitution { substitute(module("lu.ios.vitral:vitral")).using(project(":vitral")) }
}

val swiftRex = checkout("swiftrex.dir", "swift/.build/checkouts/SwiftRex").resolve("Android")
include(":swiftrex-android", ":swiftrex-compose")
project(":swiftrex-android").projectDir = swiftRex
project(":swiftrex-compose").projectDir = swiftRex.resolve("compose")
