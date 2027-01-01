// swift-tools-version:6.0
import CompilerPluginSupport
import PackageDescription
#if os(Linux)
import Foundation
#endif

// The neighbours come from GitHub, or from the folder SWIFT_MULTIPLATFORM_LOCAL, where each has its repo's name.
func library(_ repo: String) -> Package.Dependency {
    Context.environment["SWIFT_MULTIPLATFORM_LOCAL"].map { .package(path: "\($0)/\(repo)") } ?? .package(url: "https://github.com/CubanAzcuy/\(repo).git", branch: "main")
}

// The build says whether the app has Foundation on Android, Linux and the web; where it has, its value types are used.
let appFoundation = Context.environment["COMPOSE_FOUNDATION"] == "1"

let package = Package(
    name: "SwiftMultiplatform",
    platforms: [.iOS(.v17), .tvOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "SwiftMultiplatformRuntime", targets: ["SwiftMultiplatformRuntime"]),
        .library(name: "SwiftMultiplatformMolecule", targets: ["SwiftMultiplatformMolecule"]),
    ],
    dependencies: [
        // Xcode 16.4+/Swift 6.2 uses prebuilt swift-syntax, so macros don't compile swift-syntax from source.
        .package(url: "https://github.com/swiftlang/swift-syntax.git", "600.0.0"..<"700.0.0"),
        // The Kotlin an Android app needs. It has no Swift; `swift-multiplatform android build` gives it to Gradle.
        library("swift-multiplatform-android"),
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
        .target(name: "SwiftMultiplatformRuntime", dependencies: ["SwiftMultiplatformMacros", .target(name: "SwiftMultiplatformFoundation", condition: .when(platforms: [.android, .linux, .wasi]))]),
        // Optional: runs a presenter without a screen, for tests.
        .target(name: "SwiftMultiplatformMolecule", dependencies: ["SwiftMultiplatformRuntime", .target(name: "SwiftMultiplatformFoundation", condition: .when(platforms: [.android, .linux, .wasi]))]),
        // Android, Linux and WebAssembly: the few Foundation and CoreGraphics types the shared code uses. Foundation itself brings 36 MB of data. Empty elsewhere.
        .target(name: "SwiftMultiplatformFoundation", swiftSettings: appFoundation ? [.define("COMPOSE_FOUNDATION")] : []),
        .testTarget(name: "SwiftMultiplatformRuntimeTests", dependencies: ["SwiftMultiplatformRuntime"]),
        // WebAssembly's Dispatch stand-in: its logic on every platform (a link to the source file), and the main queue's order
        // against the platform's own.
        .testTarget(name: "SwiftMultiplatformFoundationTests", dependencies: [.target(name: "SwiftMultiplatformFoundation", condition: .when(platforms: [.wasi]))], swiftSettings: [.define("WASI_DISPATCH_TESTS")]),
        .testTarget(name: "SwiftMultiplatformMoleculeTests", dependencies: ["SwiftMultiplatformMolecule", "SwiftMultiplatformRuntime"]),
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
// For packages of their own that keep Foundation out on Android and Linux, such as Tile.
package.products.append(.library(name: "SwiftMultiplatformFoundation", targets: ["SwiftMultiplatformFoundation"]))
// The design libraries, each a product of its own: an app takes those whose controls it uses.
for design in ["SwiftMultiplatformMaterial3", "SwiftMultiplatformCupertino", "SwiftMultiplatformGlass"] {
    package.products.append(.library(name: design, targets: [design]))
}
// Android TV's Material. An app for a television imports it in place of SwiftMultiplatform, which comes with it.
package.products.append(.library(name: "SwiftMultiplatformTvMaterial", targets: ["SwiftMultiplatformTvMaterial"]))
package.targets += [
    .target(name: "SwiftMultiplatformTvMaterial", dependencies: ["SwiftMultiplatform", "SwiftMultiplatformMaterial3", "SwiftMultiplatformRuntime", .target(name: "SwiftMultiplatformFoundation", condition: .when(platforms: [.android, .linux]))]),
    // The UI. Shared files are for `canImport(UIKit) || os(Android) || os(Linux)`; `canImport(UIKit)` and .apple.swift files are iOS with Metal,
    // .android.swift files are Android with its own RenderNode, text layout and input,
    // and Linux compiles those that have nothing of Android in them, with .linux.swift files in place of the rest.
    .target(name: "SwiftMultiplatform", dependencies: ["SwiftMultiplatformRuntime", .product(name: "SwiftMultiplatformAndroidShim", package: "swift-multiplatform-android", condition: .when(platforms: [.android])), .target(name: "SwiftMultiplatformFoundation", condition: .when(platforms: [.android, .linux]))],
            // Experimental: frames are encoded on a thread of their own (Apple only).
            swiftSettings: Context.environment["MC_RENDER_THREAD"] != nil ? [.define("MC_RENDER_THREAD")] : [],
            linkerSettings: [.linkedLibrary("android", .when(platforms: [.android])), .linkedLibrary("log", .when(platforms: [.android]))]),
    // Material 3: Android and Linux; on Apple only its adaptive layouts, window size classes and colour maths.
    .target(name: "SwiftMultiplatformMaterial3", dependencies: ["SwiftMultiplatform", "SwiftMultiplatformRuntime", .target(name: "SwiftMultiplatformFoundation", condition: .when(platforms: [.android, .linux]))]),
    // Apple's controls. Android and Linux compile only the concentric corners.
    .target(name: "SwiftMultiplatformCupertino", dependencies: ["SwiftMultiplatform", "SwiftMultiplatformRuntime",
            // NavigationSuiteScaffold's logic and the window size classes.
            .target(name: "SwiftMultiplatformMaterial3", condition: .when(platforms: [.iOS, .tvOS, .macOS, .macCatalyst])),
            .target(name: "SwiftMultiplatformFoundation", condition: .when(platforms: [.android, .linux]))]),
    // Haze and glass. Their text and ripple are Cupertino's on Apple, Material 3's on Android and Linux.
    .target(name: "SwiftMultiplatformGlass", dependencies: ["SwiftMultiplatform", "SwiftMultiplatformRuntime", "SwiftMultiplatformCupertino",
                                                            .target(name: "SwiftMultiplatformMaterial3", condition: .when(platforms: [.android, .linux])),
                                                            .target(name: "SwiftMultiplatformFoundation", condition: .when(platforms: [.android, .linux]))]),
    // UI-module code that doesn't need UIKit (units, geometry, velocity): runs under `swift test` on macOS.
    .testTarget(name: "SwiftMultiplatformTests", dependencies: ["SwiftMultiplatform", "SwiftMultiplatformMaterial3", "SwiftMultiplatformCupertino", "SwiftMultiplatformGlass"]),
]
#endif

// Linux: the Skia player, when SKIA_DIR says where Skia is (swift-multiplatform-tools' Linux/get-skia.sh puts it in ~/dl/skia/current). Linked statically.
// With SDL_DIR too (get-sdl.sh) it can open a window.
#if os(Linux)
#if arch(arm64)
let skiaLibraries = "out/Release-linux-arm64"
let skiaSystemLibraries: [String] = []
#else
let skiaLibraries = "out/Release-linux-x64"
let skiaSystemLibraries = ["GL"]        // the x86_64 Skia has GLX in it as well
#endif
// Only with a Skia built for this processor there: without its libraries the link would end in a long list of missing symbols.
if let skia = Context.environment["SKIA_DIR"], FileManager.default.fileExists(atPath: "\(skia)/\(skiaLibraries)/libskia.a") {
    let libraries = ["skparagraph", "skshaper", "skunicode_icu", "skunicode_core", "skia", "harfbuzz", "icu", "png", "jpeg", "webp", "webp_sse41", "zlib", "expat", "wuffs", "skcms"]
    let found = libraries.filter { FileManager.default.fileExists(atPath: "\(skia)/\(skiaLibraries)/lib\($0).a") }
    let sdl = Context.environment["SDL_DIR"].flatMap { FileManager.default.fileExists(atPath: "\($0)/lib/libSDL3.a") ? $0 : nil }
    // SwiftPM takes no *version* of a package that has unsafe flags. compose-linux gives the folders and -fno-rtti itself and says so here
    // (swift-multiplatform-tools' Linux/skia-flags.sh prints them); a plain `swift build` gets them from below, which does for a branch or a folder.
    let flagsAreGiven = Context.environment["COMPOSE_SKIA_FLAGS"] == "given"
    let folders = ["-I\(skia)"] + (sdl.map { ["-I\($0)/include"] } ?? [])
    let libraryFolders = ["-L\(skia)/\(skiaLibraries)"] + (sdl.map { ["-L\($0)/lib"] } ?? [])
    let defines = [("NDEBUG", nil), ("SK_RELEASE", nil), ("_GLIBCXX_USE_CXX11_ABI", "0"), ("SK_UNICODE_AVAILABLE", nil), ("SK_UNICODE_ICU_IMPLEMENTATION", nil)] as [(String, String?)]
    let windowDefines = sdl == nil ? [] : [("COMPOSE_SDL", "1"), ("SK_GANESH", nil), ("SK_GL", nil)] as [(String, String?)]
    // Skia's libraries need each other in both directions, so a linker that reads them once, in order, gets them twice.
    // Skia links EGL and OpenGL ES directly; everything else the window needs, SDL loads when it opens.
    let linked = found + found + ["fontconfig", "freetype"] + (sdl == nil ? [] : ["SDL3", "EGL", "GLESv2"] + skiaSystemLibraries + ["m", "dl", "pthread"])
    package.targets += [
        .target(name: "SwiftMultiplatformSkia", exclude: [],
                cxxSettings: [.headerSearchPath(".")] + (defines + windowDefines).map { .define($0.0, to: $0.1) } + (flagsAreGiven ? [] : [.unsafeFlags(folders + ["-fno-rtti"])]),
                linkerSettings: (flagsAreGiven ? [] : [.unsafeFlags(libraryFolders)]) + linked.map { .linkedLibrary($0) }),
        .executableTarget(name: "linux-shot", dependencies: ["SwiftMultiplatform", "SwiftMultiplatformMaterial3", "SwiftMultiplatformCupertino", "SwiftMultiplatformGlass", "SwiftMultiplatformRuntime", "SwiftMultiplatformFoundation"], path: "Platforms/Linux/linux-shot"),
    ]
    package.products.append(.executable(name: "linux-shot", targets: ["linux-shot"]))
    // The glass hands Skia its shaders itself.
    for t in package.targets where t.name == "SwiftMultiplatform" || t.name == "SwiftMultiplatformGlass" { t.dependencies.append("SwiftMultiplatformSkia") }
    // The screen reader's side of the window, when pkg-config's folders have AccessKit (Tools/get-accesskit.sh).
    let pkgConfig: [String] = (Context.environment["PKG_CONFIG_PATH"]?.split(separator: ":").map(String.init) ?? [])
        + ["/usr/local/lib", "/usr/local/lib64", "/usr/local/share", "/usr/lib", "/usr/lib64", "/usr/share", "/usr/lib/x86_64-linux-gnu", "/usr/lib/aarch64-linux-gnu"].map { "\($0)/pkgconfig" }
    if pkgConfig.contains(where: { FileManager.default.fileExists(atPath: "\($0)/accesskit.pc") }) {
        package.targets.append(.systemLibrary(name: "CAccessKit", pkgConfig: "accesskit"))
        for t in package.targets where t.name == "SwiftMultiplatform" { t.dependencies.append("CAccessKit") }
    }
}
#endif

// Linux: the looks of the four desktops, a module of its own that an app takes or leaves. Material stays as it is.
#if os(Linux)
package.products.append(.library(name: "SwiftMultiplatformLinuxStyles", targets: ["SwiftMultiplatformLinuxStyles"]))
package.targets += [
    .target(name: "SwiftMultiplatformLinuxStyles", dependencies: ["SwiftMultiplatform", "SwiftMultiplatformMaterial3", "SwiftMultiplatformRuntime", "SwiftMultiplatformFoundation"]),
    .testTarget(name: "SwiftMultiplatformLinuxStylesTests", dependencies: ["SwiftMultiplatformLinuxStyles", "SwiftMultiplatform", "SwiftMultiplatformMaterial3", "SwiftMultiplatformRuntime"]),
]
#endif

// compose-android builds the macro once and passes it to the compiler ready-made, so apps don't compile swift-syntax.
if Context.environment["SWIFT_MULTIPLATFORM_MACROS"] != nil {
    package.dependencies = [library("swift-multiplatform-android")]
    #if os(Linux)
    package.targets.removeAll { $0.type == .macro || $0.name == "SwiftMultiplatformMacrosTests" }        // the other tests run there without the macro's sources
    #else
    package.targets.removeAll { $0.type == .macro || $0.type == .test }
    #endif
    for t in package.targets { t.dependencies.removeAll { if case .byNameItem(name: "SwiftMultiplatformMacros", _) = $0 { true } else { false } } }
}
