// swift-tools-version:6.0
import Foundation
import PackageDescription

// One app for every platform, made as swift-multiplatform new makes them. docs/multiplatform/APP_FOLDERS.md
let platform = Context.environment["COMPOSE_PLATFORM"] ?? {
    #if os(Linux)
    "linux"
    #else
    "apple"
    #endif
}()
func module(_ name: String, _ path: String, _ dependencies: [Target.Dependency] = [], without: [String] = [], defines: [String] = [], plugins: [Target.PluginUsage] = []) -> Target {
    let others = ["android", "apple", "linux", "windows"].filter { $0 != platform }
    return .target(name: name, dependencies: dependencies, path: path,
                   exclude: others.filter { FileManager.default.fileExists(atPath: "\(Context.packageDirectory)/\(path)/\($0)") } + without,
                   swiftSettings: defines.map { .define($0) }, plugins: plugins)
}

let library = Context.environment["SWIFT_MULTIPLATFORM_DIR"] ?? "\(Context.packageDirectory)/.."
// Tile, the image loader, is a package of its own. When its folder is next to SwiftMultiplatform's, the test app gets the page "Network images".
let tilePath = Context.environment["TILE_PATH"] ?? Context.packageDirectory + "/../../tile"
let hasTile = FileManager.default.fileExists(atPath: tilePath + "/Package.swift")

// SwiftMultiplatformDatabase (SQLite through GRDB) is a package of its own too, and its page is "Database". Only a copy that says how
// to build it here counts (Android/compose-android.flags, which compose-android reads). On Linux it takes the system's SQLite.
let databasePath = Context.environment["SWIFT_MULTIPLATFORM_DATABASE_PATH"] ?? Context.packageDirectory + "/../../swift-multiplatform-database"
let hasDatabase = (platform == "android" || platform == "linux") && FileManager.default.fileExists(atPath: databasePath + "/Android/compose-android.flags")

let parts: [Target.Dependency] = ["SwiftMultiplatform", "SwiftMultiplatformRuntime", "SwiftMultiplatformNavigation", "SwiftMultiplatformNavigationUI", "SwiftMultiplatformPlatformBridge", "SwiftMultiplatformStorage", "SwiftMultiplatformHttp", "SwiftMultiplatformPlayer"]
    .map { .product(name: $0, package: "SwiftMultiplatform") }
    // The page "Linux styles" needs the module of the desktops' looks, which only Linux has.
    + (platform == "linux" ? [.product(name: "SwiftMultiplatformLinuxStyles", package: "SwiftMultiplatform")] : [])

let ui = Target.Dependency.product(name: "SwiftMultiplatform", package: "SwiftMultiplatform")

let package = Package(
    name: "TestApp",
    platforms: [.iOS(.v17), .tvOS(.v17), .macOS(.v14)],
    dependencies: [.package(name: "SwiftMultiplatform", path: library)] + (hasTile ? [.package(name: "Tile", path: tilePath)] : [])
        + (hasDatabase ? [.package(name: "SwiftMultiplatformDatabase", path: databasePath)] : []),
    targets: [
        module("SharedApp", "source/app", parts + (hasTile ? [.product(name: "TileUI", package: "Tile")] : [])
                   + (hasDatabase ? ["SwiftMultiplatformDatabase", "SwiftMultiplatformDatabaseUI"].map { .product(name: $0, package: "SwiftMultiplatformDatabase") } : []),
               // Not canImport: that also finds what an earlier build with the database left behind.
               without: hasDatabase ? [] : ["Database"], defines: hasDatabase ? ["HAS_DATABASE"] : [],
               plugins: hasDatabase ? [.plugin(name: "SQLCodegenPlugin", package: "SwiftMultiplatformDatabase")] : []),
    ],
    swiftLanguageModes: [.v5]
)

// The starts. On Apple platforms that is the Xcode project.
switch platform {
case "android":
    package.products = [.library(name: "TestApp", type: .dynamic, targets: ["AndroidApp"])]
    package.targets.append(.target(name: "AndroidApp", dependencies: ["SharedApp", ui], path: "platform/android/swift",
        // Only what Android calls stays visible, so the linker can drop everything unused.
        linkerSettings: [.unsafeFlags(["-Xlinker", "--gc-sections", "-Xlinker", "--version-script=\(library)/Platforms/Android/exports.map"], .when(platforms: [.android]))]))
case "linux":
    package.products = [.executable(name: "TestApp-linux", targets: ["LinuxApp"])]
    package.targets.append(.executableTarget(name: "LinuxApp", dependencies: ["SharedApp", ui], path: "platform/linux"))
    // Draws the app's pages with Skia, without a window: layout by window size, dark mode, what a frame costs.
    package.targets.append(.testTarget(name: "SharedAppTests", dependencies: ["SharedApp", ui, .product(name: "SwiftMultiplatformRuntime", package: "SwiftMultiplatform")], path: "tests/SharedAppTests"))
default: break
}
