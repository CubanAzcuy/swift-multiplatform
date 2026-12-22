// swift-tools-version:6.0
import CompilerPluginSupport
import PackageDescription

let package = Package(
    name: "MetalCompose",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "MetalCompose", targets: ["MetalCompose"]),
        .library(name: "MetalComposeRuntime", targets: ["MetalComposeRuntime"]),
        .library(name: "Mini", type: .dynamic, targets: ["Mini"]),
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
        .target(name: "MetalComposeRuntime", dependencies: ["MetalComposeMacros", "Shim"], swiftSettings: [.unsafeFlags(["-enforce-exclusivity=unchecked", "-disable-implicit-string-processing-module-import"])]),
        // UI layer: real sources plus library.patch, drawing through droid/ instead of Metal.
        .target(name: "Shim"),
        .target(name: "MetalCompose", dependencies: ["MetalComposeRuntime", "Shim"], swiftSettings: [.unsafeFlags(["-enforce-exclusivity=unchecked", "-disable-implicit-string-processing-module-import"])]),
        .target(name: "Mini", dependencies: ["MetalCompose", "MetalComposeRuntime", "Shim"], swiftSettings: [.unsafeFlags(["-enforce-exclusivity=unchecked", "-disable-implicit-string-processing-module-import"])], linkerSettings: [.linkedLibrary("android"), .unsafeFlags(["-Xlinker", "--gc-sections", "-Xlinker", "--version-script=\(Context.packageDirectory)/exports.map"])]),
    ],
    swiftLanguageModes: [.v5]
)
