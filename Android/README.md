# Biokinetics for Android

The same app as in `App/`: its Swift, up to the store, with screens in Jetpack Compose made of Vitral's components.

| Folder | What it is |
|---|---|
| `swift/` | The Swift library the app loads: the features and the store from `App/`, and the types Kotlin sees of them |
| `shared/` | Builds that library, and packs it with the Swift runtime and the classes swift-java generates |
| `app/` | The screens, and Android's part of the app: files, sharing, language, dark mode, Back |

## Build

You need Java 21, the Android SDK and NDK (`ANDROID_HOME`, `ANDROID_NDK_HOME`), and Swift 6.4 with
[its SDK for Android](https://www.swift.org/documentation/articles/swift-sdk-for-android-getting-started.html).

```sh
swift package resolve --package-path App            # on a Mac: Vitral, whose Kotlin half is built from its checkout
swift package resolve --package-path Android/swift  # SwiftRex, the same
cd Android
./gradlew :app:installDebug
./gradlew :app:connectedDebugAndroidTest            # the suite, on a running emulator
```

The first build compiles all the Swift and takes a while. Settings go in `~/.gradle/gradle.properties`; the ones you may want:

- `swift.command`: the `swift` to run. On a Mac give the swift.org toolchain's: Xcode's can't build for Android.
- `swift.abis=x86_64` and `swift.configuration=debug`: only what an Intel emulator needs, much faster.
- `vitral.dir`, `swiftrex.dir`: other checkouts of the two. `shared/build.gradle.kts` lists the rest.

## How it fits together

- **A screen** remembers a `ViewStore` from one of `BiokineticsApp`'s stores, reads it with `select` and dispatches its actions.
  Nothing is decided in Kotlin: a change in behaviour belongs in `App/`, where both apps get it.
- **What Kotlin sees** is in `swift/Sources/BiokineticsAndroid`, one file per screen: public types around the shared view states.
  A type is `Equatable`, so that a screen redraws only when what it shows changes.
- **The texts** are the iOS app's. `generateTexts` makes Android's resources out of `App/Sources/App/Localizable.xcstrings`.
- **The store** belongs to the process (`Session`), not the activity, which Android makes again on every rotation. Leaving
  the app saves; after Android ends it, the open screens come back from the saved state and the models from disk.
