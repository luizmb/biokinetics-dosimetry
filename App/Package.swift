// swift-tools-version: 6.3
import PackageDescription

let package = Package(
    name: "BiokineticsDosimetryApp",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "Localization",       targets: ["Localization"]),
        .library(name: "AppDomain",          targets: ["AppDomain"]),
        .library(name: "HomeFeature",        targets: ["HomeFeature"]),
        .library(name: "EditorFeature",      targets: ["EditorFeature"]),
        .library(name: "CalculatorFeature",  targets: ["CalculatorFeature"]),
        .library(name: "App.Core",           targets: ["AppCore"]),
    ],
    dependencies: [
        .package(name: "biokinetics-dosimetry", path: ".."),
        .package(url: "https://github.com/SwiftRex/SwiftRex.git", branch: "main", traits: ["ReactiveConcurrency"]),
        .package(url: "https://github.com/luizmb/ReactiveConcurrency.git", from: "3.0.0"),
        .package(url: "https://github.com/luizmb/FP.git", from: "4.0.0"),
        .package(url: "https://github.com/luizmb/NetworkTools.git", branch: "main"),
        .package(url: "https://github.com/CoreOffice/XMLCoder.git", from: "0.17.0"),
        .package(url: "https://github.com/luizmb/Vitral.git", from: "0.6.0"),
    ],
    targets: [

        // MARK: - Shared visual + domain types used by all feature targets

        // Every string on screen, by token (generated from the app's Localizable.xcstrings by
        // Scripts/GenerateStrings.swift).
        .target(name: "Localization"),

        .target(
            name: "AppDomain",
            dependencies: [
                "Localization",
                .product(name: "Domain",   package: "biokinetics-dosimetry"),
                .product(name: "Parser",   package: "biokinetics-dosimetry"),
                .product(name: "FP",       package: "FP"),
                .product(name: "FPMacros", package: "FP"),
                .product(name: "Vitral", package: "Vitral"),
            ]
        ),

        // MARK: - Feature targets

        .target(
            name: "HomeFeature",
            dependencies: [
                "Localization",
                "AppDomain",
                .product(name: "Domain",                package: "biokinetics-dosimetry"),
                .product(name: "Parser",                package: "biokinetics-dosimetry"),
                .product(name: "FP",                    package: "FP"),
                .product(name: "SwiftRex",              package: "SwiftRex"),
                .product(name: "SwiftRex.Architecture", package: "SwiftRex"),
                .product(name: "SwiftRex.ReactiveConcurrency", package: "SwiftRex"),
                .product(name: "ReactiveConcurrency",   package: "ReactiveConcurrency"),
                .product(name: "Vitral",                package: "Vitral"),
            ]
        ),

        .target(
            name: "EditorFeature",
            dependencies: [
                "Localization",
                "AppDomain",
                .product(name: "Domain",                  package: "biokinetics-dosimetry"),
                .product(name: "SwiftRex",                package: "SwiftRex"),
                .product(name: "SwiftRex.Architecture",   package: "SwiftRex"),
                .product(name: "SwiftRex.ReactiveConcurrency",    package: "SwiftRex"),
                .product(name: "Vitral",                package: "Vitral"),
            ]
        ),

        .target(
            name: "CalculatorFeature",
            dependencies: [
                "Localization",
                "AppDomain",
                .product(name: "Domain",                  package: "biokinetics-dosimetry"),
                .product(name: "Solver",                  package: "biokinetics-dosimetry"),
                .product(name: "FP",                      package: "FP"),
                .product(name: "SwiftRex",                package: "SwiftRex"),
                .product(name: "SwiftRex.Architecture",   package: "SwiftRex"),
                .product(name: "SwiftRex.ReactiveConcurrency",    package: "SwiftRex"),
                .product(name: "Vitral",                package: "Vitral"),
            ]
        ),

        // MARK: - App core (wires features + navigation + home)

        .target(
            name: "AppCore",
            dependencies: [
                "Localization",
                "AppDomain",
                "HomeFeature",
                "EditorFeature",
                "CalculatorFeature",
                .product(name: "Domain",                package: "biokinetics-dosimetry"),
                .product(name: "Parser",                package: "biokinetics-dosimetry"),
                .product(name: "Solver",                package: "biokinetics-dosimetry"),
                .product(name: "SwiftRex",              package: "SwiftRex"),
                .product(name: "SwiftRex.SwiftUI",      package: "SwiftRex"),
                .product(name: "SwiftRex.Architecture", package: "SwiftRex"),
                .product(name: "SwiftRex.Operators",    package: "SwiftRex"),
                .product(name: "FP",                    package: "FP"),
                .product(name: "CoreFP",                package: "FP"),
                .product(name: "CoreFPOperators",       package: "FP"),
                .product(name: "FPMacros",              package: "FP"),
                .product(name: "Core",                  package: "NetworkTools"),
                .product(name: "XMLCoder",              package: "XMLCoder"),
                .product(name: "Vitral",                package: "Vitral"),
            ]
        ),

        // MARK: - Tests

        .testTarget(
            name: "EditorFeatureTests",
            dependencies: [
                "EditorFeature",
                "Localization",
                "AppDomain",
                .product(name: "FP",                   package: "FP"),
                .product(name: "SwiftRex",             package: "SwiftRex"),
                .product(name: "SwiftRex.Architecture", package: "SwiftRex"),
                .product(name: "SwiftRex.Testing",     package: "SwiftRex"),
            ]
        ),
        .testTarget(
            name: "CalculatorFeatureTests",
            dependencies: [
                "CalculatorFeature",
                .product(name: "Domain",               package: "biokinetics-dosimetry"),
                .product(name: "Solver",               package: "biokinetics-dosimetry"),
                .product(name: "SwiftRex",             package: "SwiftRex"),
                .product(name: "SwiftRex.Architecture", package: "SwiftRex"),
                .product(name: "SwiftRex.Testing",     package: "SwiftRex"),
            ]
        ),
        .testTarget(
            name: "AppCoreTests",
            dependencies: [
                "AppCore",
                "Localization",
                "AppDomain",
                "HomeFeature",
                "EditorFeature",
                "CalculatorFeature",
                .product(name: "FP",                   package: "FP"),
                .product(name: "SwiftRex.SwiftUI",     package: "SwiftRex"),
                .product(name: "Core",                 package: "NetworkTools"),
                .product(name: "SwiftRex",             package: "SwiftRex"),
                .product(name: "SwiftRex.Architecture", package: "SwiftRex"),
                .product(name: "SwiftRex.Testing",     package: "SwiftRex"),
                .product(name: "ReactiveConcurrency",   package: "ReactiveConcurrency"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)
