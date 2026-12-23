import java.io.ByteArrayOutputStream
import javax.inject.Inject
import org.gradle.process.ExecOperations

// The Swift half of the app: builds the package in `../swift` for Android, and packs the library, the Swift runtime and
// the classes swift-java generates to reach it.
//
// Needs Swift 6.4 with its Android SDK, and ANDROID_NDK_HOME. Settings, each a Gradle property:
//   swift.command        the `swift` to run ("swift")
//   swift.sdks           the folder Swift SDKs are installed in (SwiftPM's own)
//   swift.scratch        SwiftPM's build folder (`swift/.build`)
//   swift.abis           what to build for ("arm64-v8a,x86_64")
//   swift.configuration  "release" or "debug"
plugins { alias(libs.plugins.android.library) }

abstract class BuildSwift : DefaultTask() {
    @get:Inject abstract val execution: ExecOperations

    @get:InputFiles
    @get:PathSensitive(PathSensitivity.RELATIVE)
    abstract val sources: ConfigurableFileCollection

    @get:Input abstract val command: Property<String>
    @get:Input abstract val abis: ListProperty<String>
    @get:Input abstract val configuration: Property<String>
    @get:Input @get:Optional abstract val sdks: Property<String>
    @get:Input abstract val ndk: Property<String>
    @get:Internal abstract val packageFolder: DirectoryProperty
    @get:Internal abstract val scratch: DirectoryProperty

    @get:OutputDirectory abstract val libraries: DirectoryProperty
    @get:OutputDirectory abstract val classes: DirectoryProperty

    @TaskAction
    fun build() {
        val home = File(System.getProperty("user.home"))
        val sdkFolder = sdks.orNull?.let(::File)
            ?: listOf("Library/org.swift.swiftpm/swift-sdks", ".swiftpm/swift-sdks", ".config/swiftpm/swift-sdks").map(home::resolve).firstOrNull(File::isDirectory)
            ?: throw GradleException("No Swift SDKs folder. Install the Swift SDK for Android, or set swift.sdks.")
        val bundle = sdkFolder.listFiles().orEmpty().firstOrNull { it.name.endsWith("_android.artifactbundle") }
            ?: throw GradleException("No Swift SDK for Android in $sdkFolder.")

        val libraryFolder = libraries.get().asFile.also { it.deleteRecursively() }
        abis.get().forEach { abi ->
            val architecture = checkNotNull(mapOf("arm64-v8a" to "aarch64", "x86_64" to "x86_64")[abi]) { "Swift isn't built for $abi." }
            val arguments = listOf(
                command.get(), "build", "--disable-sandbox", "--package-path", packageFolder.get().asFile.path,
                "--scratch-path", scratch.get().asFile.path, "--swift-sdks-path", sdkFolder.path,
                "--swift-sdk", bundle.name.removeSuffix(".artifactbundle"), "--triple", "$architecture-unknown-linux-android28",
                "-c", configuration.get(),
            )
            execution.exec { commandLine(arguments) }
            val products = ByteArrayOutputStream()
            execution.exec { commandLine(arguments + "--show-bin-path"); standardOutput = products }

            val folder = libraryFolder.resolve(abi).also(File::mkdirs)
            File(products.toString().trim()).resolve("libBiokineticsAndroid.so").copyTo(folder.resolve("libBiokineticsAndroid.so"))
            val runtime = bundle.resolve("swift-android/swift-resources/usr/lib/swift-$architecture/android")
            RUNTIME.forEach { runtime.resolve(it).copyTo(folder.resolve(it)) }
            File(ndk.get()).resolve("toolchains/llvm/prebuilt").listFiles().orEmpty().first(File::isDirectory)
                .resolve("sysroot/usr/lib/$architecture-linux-android/libc++_shared.so").copyTo(folder.resolve("libc++_shared.so"))
        }

        val classFolder = classes.get().asFile.also { it.deleteRecursively() }
        val built = scratch.get().asFile
        built.resolve("plugins/outputs/swift/BiokineticsAndroid/destination/JExtractSwiftPlugin/src/generated/java").copyRecursively(classFolder)
        built.resolve("checkouts/swift-java/SwiftKitCore/src/main/java").copyRecursively(classFolder)
        // Two of its annotations are described with ones only a desktop Java has.
        listOf("ThreadSafe", "Unsigned").map { classFolder.resolve("org/swift/swiftkit/core/annotations/$it.java") }.forEach { file ->
            file.writeText(file.readLines().filterNot { it.startsWith("import jdk.jfr.") || it.startsWith("@Label(") || it.startsWith("@Description(") }.joinToString("\n"))
        }
    }

    private companion object {
        /** What the library links to, and what those link to. */
        val RUNTIME = listOf(
            "libBlocksRuntime.so", "libFoundation.so", "libFoundationEssentials.so", "libFoundationInternationalization.so", "libFoundationXML.so",
            "lib_FoundationICU.so", "libdispatch.so", "libswiftAndroid.so", "libswiftCore.so", "libswiftDispatch.so", "libswiftObservation.so",
            "libswiftSwiftOnoneSupport.so", "libswiftSynchronization.so", "libswift_Builtin_float.so", "libswift_Concurrency.so",
            "libswift_RegexParser.so", "libswift_StringProcessing.so", "libswift_math.so",
        )
    }
}

val ndkFolder = providers.environmentVariable("ANDROID_NDK_HOME")
val buildSwift = tasks.register<BuildSwift>("buildSwift") {
    val root = layout.projectDirectory.dir("../..")
    sources.from(
        fileTree(root.dir("Sources")), fileTree(root.dir("App/Sources")), fileTree(root.dir("Android/swift/Sources")),
        listOf("Package.swift", "App/Package.swift", "Android/swift/Package.swift", "Android/swift/Package.resolved").map(root::file),
        providers.gradleProperty("swiftrex.dir").map { fileTree("$it/Sources") }.orElse(provider { fileTree(root.dir("Android/swift/none")) }),
    )
    command.set(providers.gradleProperty("swift.command").orElse("swift"))
    abis.set(providers.gradleProperty("swift.abis").orElse("arm64-v8a,x86_64").map { it.split(",") })
    configuration.set(providers.gradleProperty("swift.configuration").orElse("release"))
    sdks.set(providers.gradleProperty("swift.sdks"))
    ndk.set(ndkFolder)
    packageFolder.set(root.dir("Android/swift"))
    scratch.set(layout.dir(providers.gradleProperty("swift.scratch").map(::File)).orElse(root.dir("Android/swift/.build")))
}

androidComponents {
    onVariants { variant ->
        variant.sources.jniLibs?.addGeneratedSourceDirectory(buildSwift, BuildSwift::libraries)
        variant.sources.java?.addGeneratedSourceDirectory(buildSwift, BuildSwift::classes)
    }
}

android {
    namespace = "lu.ios.biokinetics.shared"
    compileSdk { version = release(37) { minorApiLevel = 2 } }
    // Strips the libraries. Without its version Gradle looks for another NDK, and packs them whole.
    ndkFolder.orNull?.let { folder ->
        ndkPath = folder
        ndkVersion = File(folder, "source.properties").readLines().first { it.startsWith("Pkg.Revision") }.substringAfter("= ")
    }
    defaultConfig {
        minSdk = 28
        consumerProguardFiles("consumer-rules.pro")
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    lint { checkGeneratedSources = false }
}
