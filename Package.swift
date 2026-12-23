// swift-tools-version:6.0
import CompilerPluginSupport
import PackageDescription

let package = Package(
    name: "MetalCompose",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "MetalComposeRuntime", targets: ["MetalComposeRuntime"]),
        .library(name: "ComposeNavigation", targets: ["ComposeNavigation"]),
        .library(name: "ComposeStorage", targets: ["ComposeStorage"]),
        .library(name: "ComposeHttp", targets: ["ComposeHttp"]),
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
        .target(name: "MetalComposeRuntime", dependencies: ["MetalComposeMacros", .target(name: "ComposeFoundation", condition: .when(platforms: [.android, .linux]))]),
        // Platform-free Navigation 3 engine (modeled on androidx.navigation3): NavKey, NavBackStack,
        // NavEntry, decorators, NavResultStore/EventBus, SceneStrategy, SeekableTransitionState, NavDisplay.
        .target(name: "ComposeNavigation", dependencies: ["MetalComposeRuntime", .target(name: "ComposeFoundation", condition: .when(platforms: [.android, .linux]))]),
        // Android and Linux: the few Foundation and CoreGraphics types the shared code uses. Foundation itself brings 36 MB of data. Empty elsewhere.
        .target(name: "ComposeFoundation"),
        // Folders, settings, secrets and encrypted files. Android uses the Keystore and Cipher, Apple the Keychain and CryptoKit, Linux OpenSSL.
        .target(name: "ComposeStorage", dependencies: ["MetalComposeRuntime", .target(name: "ComposeFoundation", condition: .when(platforms: [.android, .linux])),
                                                       .target(name: "CComposeCrypto", condition: .when(platforms: [.linux]))]),
        // HTTP without Foundation: HttpURLConnection on Android, URLSession on Apple, libcurl on Linux.
        .target(name: "ComposeHttp", dependencies: [.target(name: "ComposeFoundation", condition: .when(platforms: [.android, .linux])),
                                                    .target(name: "CComposeCurl", condition: .when(platforms: [.linux]))]),
        .systemLibrary(name: "CComposeCrypto", providers: [.apt(["libssl-dev"])]),
        .systemLibrary(name: "CComposeCurl", providers: [.apt(["libcurl4-openssl-dev"])]),
        .testTarget(name: "ComposeStorageTests", dependencies: ["ComposeStorage", "MetalComposeRuntime"]),
        .testTarget(name: "ComposeHttpTests", dependencies: ["ComposeHttp"]),
        .testTarget(name: "MetalComposeRuntimeTests", dependencies: ["MetalComposeRuntime"]),
        .testTarget(name: "ComposeNavigationTests", dependencies: ["ComposeNavigation", "MetalComposeRuntime"]),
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

// The UI layer runs on iOS and Android, both built on a Mac, and on Linux. Other hosts build the runtime and the macros only.
#if os(macOS) || os(Linux)
package.products.append(.library(name: "MetalCompose", targets: ["MetalCompose"]))
package.targets += [
    // The UI. Shared files are for `canImport(UIKit) || os(Android) || os(Linux)`; `canImport(UIKit)` and .apple.swift files are iOS with Metal,
    // .android.swift files are Android with its own RenderNode, text layout and input,
    // and Linux compiles those that have nothing of Android in them, with .linux.swift files in place of the rest.
    .target(name: "MetalCompose", dependencies: ["MetalComposeRuntime", .target(name: "ComposeFoundation", condition: .when(platforms: [.android, .linux]))],
            linkerSettings: [.linkedLibrary("android", .when(platforms: [.android])), .linkedLibrary("log", .when(platforms: [.android]))]),
    // UI-module code that doesn't need UIKit (units, geometry, velocity): runs under `swift test` on macOS.
    .testTarget(name: "MetalComposeTests", dependencies: ["MetalCompose"]),
]
#endif

// compose-android builds the macro once and passes it to the compiler ready-made, so apps don't compile swift-syntax.
if Context.environment["METALCOMPOSE_MACROS"] != nil {
    package.dependencies = []
    package.targets.removeAll { $0.type == .macro || $0.type == .test }
    for t in package.targets { t.dependencies.removeAll { if case .byNameItem(name: "MetalComposeMacros", _) = $0 { true } else { false } } }
}
