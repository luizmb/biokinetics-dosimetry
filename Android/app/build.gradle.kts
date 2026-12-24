import javax.inject.Inject
import org.gradle.process.ExecOperations

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.compose.compiler)
}

/** Android's copies of the app's texts, from the one catalogue both apps are translated in. */
abstract class GenerateTexts : DefaultTask() {
    @get:Inject abstract val execution: ExecOperations

    @get:InputFile
    @get:PathSensitive(PathSensitivity.NONE)
    abstract val catalogue: RegularFileProperty

    @get:InputFiles
    @get:PathSensitive(PathSensitivity.NAME_ONLY)
    abstract val scripts: ConfigurableFileCollection

    @get:Input abstract val command: ListProperty<String>
    @get:OutputDirectory abstract val resources: DirectoryProperty
    @get:OutputDirectory abstract val assets: DirectoryProperty

    @TaskAction
    fun generate() {
        val (strings, texts) = scripts.files.sortedBy(File::getName)
        resources.get().asFile.deleteRecursively()
        execution.exec { commandLine(command.get() + listOf(strings.path, catalogue.get().asFile.path, resources.get().asFile.path)) }
        execution.exec { commandLine(command.get() + listOf(texts.path, catalogue.get().asFile.path, assets.file("texts.json").get().asFile.path)) }
    }
}

val generateTexts = tasks.register<GenerateTexts>("generateTexts") {
    val shared = layout.projectDirectory.dir("../../App")
    catalogue.set(shared.file("Sources/App/Localizable.xcstrings"))
    scripts.from(shared.file("Scripts/GenerateAndroidStrings.swift"), shared.file("Scripts/GenerateTexts.swift"))
    command.set(providers.gradleProperty("swift.script").orElse("swift").map { it.split(" ") })
}

androidComponents {
    onVariants { variant ->
        variant.sources.res?.addGeneratedSourceDirectory(generateTexts, GenerateTexts::resources)
        variant.sources.assets?.addGeneratedSourceDirectory(generateTexts, GenerateTexts::assets)
    }
}

android {
    namespace = "lu.ios.biokinetics"
    compileSdk { version = release(37) { minorApiLevel = 2 } }
    // Strips the libraries. Without its version Gradle looks for another NDK, and packs them whole.
    providers.environmentVariable("ANDROID_NDK_HOME").orNull?.let { folder ->
        ndkPath = folder
        ndkVersion = File(folder, "source.properties").readLines().first { it.startsWith("Pkg.Revision") }.substringAfter("= ")
    }
    defaultConfig {
        applicationId = "lu.ios.biokinetics"
        minSdk = 28
        targetSdk = 36
        versionCode = 11
        versionName = "0.4.0"
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        // Only what the Swift half is built for: a library's copy for another processor would let the app install there, and crash.
        ndk { abiFilters += providers.gradleProperty("swift.abis").getOrElse("arm64-v8a,x86_64").split(",") }
    }
    androidResources { generateLocaleConfig = true }
    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
            // Not for the Play Store yet: signed so that it installs.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    buildFeatures { compose = true }
    lint {
        warningsAsErrors = true
        disable += setOf("GradleDependency", "AndroidGradlePluginVersion", "NewerVersionAvailable", "OldTargetApi")
        // It only reads processors written out in this file, and `abiFilters` gets them from a property: x86_64 is there.
        disable += "ChromeOsAbiSupport"
    }
}

dependencies {
    implementation(project(":shared"))
    implementation(project(":swiftrex-android"))
    implementation(project(":swiftrex-compose"))
    implementation(libs.vitral)
    implementation(platform(libs.compose.bom))
    implementation(libs.compose.foundation)
    implementation(libs.compose.material3)
    implementation(libs.activity.compose)
    androidTestImplementation(platform(libs.compose.bom))
    androidTestImplementation(libs.compose.test.junit4)
    androidTestImplementation(libs.androidx.test.runner)
    androidTestImplementation(libs.junit)
}
