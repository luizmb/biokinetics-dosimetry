// swift-tools-version: 6.3
import PackageDescription

// The app's Swift, as the one library the Android app loads: the features and the store from `App/`, and what Kotlin sees
// of them. swift-java writes the Kotlin side of this package's public types when it is built.
let package = Package(
    name: "BiokineticsAndroid",
    platforms: [.macOS(.v26)],
    products: [.library(name: "BiokineticsAndroid", type: .dynamic, targets: ["BiokineticsAndroid"])],
    dependencies: [
        .package(name: "App", path: "../../App"),
        .package(url: "https://github.com/SwiftRex/SwiftRex.git", branch: "feature/android-view-store", traits: ["ReactiveConcurrency"]),
        .package(url: "https://github.com/swiftlang/swift-java.git", exact: "0.7.0")
    ],
    targets: [
        .target(
            name: "BiokineticsAndroid",
            dependencies: [
                .product(name: "App.Core", package: "App"),
                .product(name: "AppDomain", package: "App"),
                .product(name: "HomeFeature", package: "App"),
                .product(name: "EditorFeature", package: "App"),
                .product(name: "CalculatorFeature", package: "App"),
                .product(name: "Localization", package: "App"),
                .product(name: "SwiftRex", package: "SwiftRex"),
                .product(name: "SwiftRex.Android", package: "SwiftRex"),
                .product(name: "SwiftRex.Architecture", package: "SwiftRex"),
                .product(name: "SwiftJavaStatic", package: "swift-java")
            ],
            exclude: ["swift-java.config"],
            plugins: [.plugin(name: "JExtractSwiftPlugin", package: "swift-java")]
        )
    ],
    swiftLanguageModes: [.v6]
)
