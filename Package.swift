// swift-tools-version:6.0
import CompilerPluginSupport
import PackageDescription
#if os(Linux)
import Foundation
#endif

let package = Package(
    name: "SwiftMultiplatform",
    platforms: [.iOS(.v17), .tvOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "SwiftMultiplatformRuntime", targets: ["SwiftMultiplatformRuntime"]),
        .library(name: "SwiftMultiplatformNavigation", targets: ["SwiftMultiplatformNavigation"]),
        .library(name: "SwiftMultiplatformPlatformBridge", targets: ["SwiftMultiplatformPlatformBridge"]),
        .library(name: "SwiftMultiplatformStorage", targets: ["SwiftMultiplatformStorage"]),
        .library(name: "SwiftMultiplatformHttp", targets: ["SwiftMultiplatformHttp"]),
    ],
    dependencies: [
        // Xcode 16.4+/Swift 6.2 uses prebuilt swift-syntax, so macros don't compile swift-syntax from source.
        .package(url: "https://github.com/swiftlang/swift-syntax.git", "600.0.0"..<"700.0.0"),
    ],
    targets: [
        // The "compiler plugin": @Composable body macro (SwiftSyntax).
        .macro(
            name: "SwiftMultiplatformMacros",
            dependencies: [
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
            ]
        ),
        // Platform-free runtime: slot table, composer, recomposer, snapshot state. No UIKit/Metal.
        .target(name: "SwiftMultiplatformRuntime", dependencies: ["SwiftMultiplatformMacros", .target(name: "SwiftMultiplatformFoundation", condition: .when(platforms: [.android, .linux]))]),
        // Platform-free Navigation 3 engine (modeled on androidx.navigation3): NavKey, NavBackStack,
        // NavEntry, decorators, NavResultStore/EventBus, SceneStrategy, SeekableTransitionState. NavDisplay is in SwiftMultiplatformNavigationUI.
        .target(name: "SwiftMultiplatformNavigation", dependencies: ["SwiftMultiplatformRuntime", .target(name: "SwiftMultiplatformFoundation", condition: .when(platforms: [.android, .linux]))]),
        // Launchers of other activities, permissions and the platform's services. Its Android half is in the Kotlin host.
        .target(name: "SwiftMultiplatformPlatformBridge", dependencies: ["SwiftMultiplatformRuntime", .target(name: "SwiftMultiplatformFoundation", condition: .when(platforms: [.android, .linux]))]),
        .testTarget(name: "SwiftMultiplatformPlatformBridgeTests", dependencies: ["SwiftMultiplatformPlatformBridge", "SwiftMultiplatformRuntime"]),
        // Android and Linux: the few Foundation and CoreGraphics types the shared code uses. Foundation itself brings 36 MB of data. Empty elsewhere.
        .target(name: "SwiftMultiplatformFoundation"),
        // Folders, settings, secrets and encrypted files. Android uses the Keystore and Cipher, Apple the Keychain and CryptoKit, Linux OpenSSL.
        .target(name: "SwiftMultiplatformStorage", dependencies: ["SwiftMultiplatformRuntime", .target(name: "SwiftMultiplatformFoundation", condition: .when(platforms: [.android, .linux])),
                                                       .target(name: "CSwiftMultiplatformCrypto", condition: .when(platforms: [.linux]))]),
        // HTTP without Foundation: HttpURLConnection on Android, URLSession on Apple, libcurl on Linux.
        .target(name: "SwiftMultiplatformHttp", dependencies: [.target(name: "SwiftMultiplatformFoundation", condition: .when(platforms: [.android, .linux])),
                                                    .target(name: "CSwiftMultiplatformCurl", condition: .when(platforms: [.linux]))]),
        .systemLibrary(name: "CSwiftMultiplatformCrypto", providers: [.apt(["libssl-dev"])]),
        .systemLibrary(name: "CSwiftMultiplatformCurl", providers: [.apt(["libcurl4-openssl-dev"])]),
        .testTarget(name: "SwiftMultiplatformStorageTests", dependencies: ["SwiftMultiplatformStorage", "SwiftMultiplatformRuntime"]),
        .testTarget(name: "SwiftMultiplatformHttpTests", dependencies: ["SwiftMultiplatformHttp"]),
        .testTarget(name: "SwiftMultiplatformRuntimeTests", dependencies: ["SwiftMultiplatformRuntime"]),
        .testTarget(name: "SwiftMultiplatformNavigationTests", dependencies: ["SwiftMultiplatformNavigation", "SwiftMultiplatformRuntime"]),
        .testTarget(
            name: "SwiftMultiplatformMacrosTests",
            dependencies: [
                "SwiftMultiplatformMacros",
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacroExpansion", package: "swift-syntax"),
            ]
        ),
    ],
    swiftLanguageModes: [.v5],
    cxxLanguageStandard: .cxx20
)

// The UI layer runs on iOS and Android, both built on a Mac, and on Linux. Other hosts build the runtime and the macros only.
#if os(macOS) || os(Linux)
package.products.append(.library(name: "SwiftMultiplatform", targets: ["SwiftMultiplatform"]))
package.products.append(.library(name: "SwiftMultiplatformNavigationUI", targets: ["SwiftMultiplatformNavigationUI"]))
package.products.append(.library(name: "SwiftMultiplatformPlayer", targets: ["SwiftMultiplatformPlayer"]))
// The UI, the player, navigation and the platform bridge in one: for an Xcode project whose app and test bundle both link the package. With two products Xcode
// puts one copy of the UI in the app and another in a framework for the tests, each with its own state.
package.products.append(.library(name: "SwiftMultiplatformAll", targets: ["SwiftMultiplatformRuntime", "SwiftMultiplatform", "SwiftMultiplatformPlayer", "SwiftMultiplatformNavigation", "SwiftMultiplatformNavigationUI", "SwiftMultiplatformPlatformBridge"]))
// For packages of their own that keep Foundation out on Android and Linux, such as Tile.
package.products.append(.library(name: "SwiftMultiplatformFoundation", targets: ["SwiftMultiplatformFoundation"]))
package.targets += [
    // The UI. Shared files are for `canImport(UIKit) || os(Android) || os(Linux)`; `canImport(UIKit)` and .apple.swift files are iOS with Metal,
    // .android.swift files are Android with its own RenderNode, text layout and input,
    // and Linux compiles those that have nothing of Android in them, with .linux.swift files in place of the rest.
    .target(name: "SwiftMultiplatform", dependencies: ["SwiftMultiplatformRuntime", .target(name: "SwiftMultiplatformFoundation", condition: .when(platforms: [.android, .linux]))],
            linkerSettings: [.linkedLibrary("android", .when(platforms: [.android])), .linkedLibrary("log", .when(platforms: [.android]))]),
    // UI-module code that doesn't need UIKit (units, geometry, velocity): runs under `swift test` on macOS.
    .testTarget(name: "SwiftMultiplatformTests", dependencies: ["SwiftMultiplatform"]),
    // navigation3-ui over SwiftMultiplatformNavigation's engine: NavDisplay, on iOS, tvOS, Android and Linux. Empty elsewhere.
    .target(name: "SwiftMultiplatformNavigationUI", dependencies: ["SwiftMultiplatform", "SwiftMultiplatformNavigation", "SwiftMultiplatformRuntime",
            .target(name: "SwiftMultiplatformFoundation", condition: .when(platforms: [.android, .linux]))]),
    .testTarget(name: "SwiftMultiplatformNavigationUITests", dependencies: ["SwiftMultiplatformNavigationUI", "SwiftMultiplatformNavigation", "SwiftMultiplatform", "SwiftMultiplatformRuntime"]),
    // Video playback. The Android app also adds Platforms/Android/player, which brings Media3; apps without video leave both out.
    .target(name: "SwiftMultiplatformPlayer", dependencies: ["SwiftMultiplatform", "SwiftMultiplatformRuntime", .target(name: "SwiftMultiplatformFoundation", condition: .when(platforms: [.android, .linux]))]),
    .testTarget(name: "SwiftMultiplatformPlayerTests", dependencies: ["SwiftMultiplatformPlayer", "SwiftMultiplatform", "SwiftMultiplatformRuntime"]),
]
#endif

// Linux: the Skia player, when SKIA_DIR says where Skia is (Platforms/Linux/get-skia.sh puts it in ~/dl/skia/current). Linked statically.
// With SDL_DIR too (get-sdl.sh) it can open a window.
#if os(Linux)
if let skia = Context.environment["SKIA_DIR"] {
    let libraries = ["skparagraph", "skshaper", "skunicode_icu", "skunicode_core", "skia", "harfbuzz", "icu", "png", "jpeg", "webp", "webp_sse41", "zlib", "expat", "wuffs", "skcms"]
    let found = libraries.filter { FileManager.default.fileExists(atPath: "\(skia)/out/Release-linux-arm64/lib\($0).a") }
    let sdl = Context.environment["SDL_DIR"].flatMap { FileManager.default.fileExists(atPath: "\($0)/lib/libSDL3.a") ? $0 : nil }
    let windowFlags = sdl.map { ["-I\($0)/include", "-DCOMPOSE_SDL=1", "-DSK_GANESH", "-DSK_GL"] } ?? []
    // Skia links EGL and OpenGL ES directly; everything else the window needs, SDL loads when it opens.
    let windowLibraries = sdl.map { ["-L\($0)/lib", "-lSDL3", "-lEGL", "-lGLESv2", "-lm", "-ldl", "-lpthread"] } ?? []
    package.targets += [
        .target(name: "SwiftMultiplatformSkia", exclude: [], cxxSettings: [.headerSearchPath("."), .unsafeFlags(["-I\(skia)", "-fno-rtti", "-DNDEBUG", "-DSK_RELEASE", "-D_GLIBCXX_USE_CXX11_ABI=0", "-DSK_UNICODE_AVAILABLE", "-DSK_UNICODE_ICU_IMPLEMENTATION"] + windowFlags)],
                linkerSettings: [.unsafeFlags(["-L\(skia)/out/Release-linux-arm64", "-Xlinker", "--start-group"] + found.map { "-l\($0)" } + ["-Xlinker", "--end-group", "-lfontconfig", "-lfreetype"] + windowLibraries)]),
        .executableTarget(name: "linux-shot", dependencies: ["SwiftMultiplatform", "SwiftMultiplatformRuntime", "SwiftMultiplatformFoundation"], path: "Platforms/Linux/linux-shot"),
    ]
    package.products.append(.executable(name: "linux-shot", targets: ["linux-shot"]))
    for t in package.targets where t.name == "SwiftMultiplatform" { t.dependencies.append("SwiftMultiplatformSkia") }
}
#endif

// Linux: the looks of the four desktops, a module of its own that an app takes or leaves. Material stays as it is.
#if os(Linux)
package.products.append(.library(name: "SwiftMultiplatformLinuxStyles", targets: ["SwiftMultiplatformLinuxStyles"]))
package.targets += [
    .target(name: "SwiftMultiplatformLinuxStyles", dependencies: ["SwiftMultiplatform", "SwiftMultiplatformRuntime", "SwiftMultiplatformFoundation"]),
    .testTarget(name: "SwiftMultiplatformLinuxStylesTests", dependencies: ["SwiftMultiplatformLinuxStyles", "SwiftMultiplatform", "SwiftMultiplatformRuntime"]),
]
#endif

// compose-android builds the macro once and passes it to the compiler ready-made, so apps don't compile swift-syntax.
if Context.environment["SWIFT_MULTIPLATFORM_MACROS"] != nil {
    package.dependencies = []
    package.targets.removeAll { $0.type == .macro || $0.type == .test }
    for t in package.targets { t.dependencies.removeAll { if case .byNameItem(name: "SwiftMultiplatformMacros", _) = $0 { true } else { false } } }
}
