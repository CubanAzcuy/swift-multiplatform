// swift-tools-version:6.0
import CompilerPluginSupport
import PackageDescription

let package = Package(
    name: "MetalCompose",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "MetalComposeRuntime", targets: ["MetalComposeRuntime"]),
    ],
    dependencies: [
        // Xcode 16.4+/Swift 6.2 uses prebuilt swift-syntax, so macros don't compile swift-syntax from source.
        .package(url: "https://github.com/swiftlang/swift-syntax.git", "600.0.0"..<"700.0.0"),
    ],
    targets: [
        // The "compiler plugin": @Composable body macro (SwiftSyntax).
        .macro(
            name: "MetalComposeMacros",
            dependencies: [
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
            ]
        ),
        // Platform-free runtime: slot table, composer, recomposer, snapshot state. No UIKit/Metal.
        .target(name: "MetalComposeRuntime", dependencies: ["MetalComposeMacros"]),
        .testTarget(name: "MetalComposeRuntimeTests", dependencies: ["MetalComposeRuntime"]),
        .testTarget(
            name: "MetalComposeMacrosTests",
            dependencies: [
                "MetalComposeMacros",
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacroExpansion", package: "swift-syntax"),
            ]
        ),
    ],
    swiftLanguageModes: [.v5]
)

// The UI layer still needs Apple frameworks. Other hosts build the runtime and the macros only.
#if os(macOS)
package.products.append(.library(name: "MetalCompose", targets: ["MetalCompose"]))
package.targets += [
    // iOS UI layer + Metal renderer (files are guarded with `#if canImport(UIKit)`).
    .target(name: "MetalCompose", dependencies: ["MetalComposeRuntime"]),
    // UI-module code that doesn't need UIKit (units, geometry, velocity): runs under `swift test` on macOS.
    .testTarget(name: "MetalComposeTests", dependencies: ["MetalCompose"]),
]
#endif
