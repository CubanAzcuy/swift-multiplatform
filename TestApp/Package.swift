// swift-tools-version:6.0
import Foundation
import PackageDescription

// Made as swift-multiplatform new makes apps (docs/multiplatform/APP_FOLDERS.md), but for Android and Linux only: its pages are Material's,
// which Apple's platforms don't have. The test app for iPhone, iPad, Mac and Apple TV is MacTestApp.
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

// The library is the folder above, which has to be called swift-multiplatform; the others come from GitHub, or from the folder
// SWIFT_MULTIPLATFORM_LOCAL, where each has its repo's name.
let local = Context.environment["SWIFT_MULTIPLATFORM_LOCAL"]
func library(_ repo: String) -> Package.Dependency {
    local.map { .package(path: "\($0)/\(repo)") } ?? .package(url: "https://github.com/CubanAzcuy/\(repo).git", branch: "main")
}
// The page "Database" is on Android and Linux.
let hasDatabase = platform == "android" || platform == "linux"

// Material 3 for the pages, glass and haze for theirs, Cupertino for its concentric corners.
let designs = ["SwiftMultiplatformMaterial3", "SwiftMultiplatformCupertino", "SwiftMultiplatformGlass"]
let parts: [Target.Dependency] = (["SwiftMultiplatform", "SwiftMultiplatformRuntime"] + designs)
    .map { .product(name: $0, package: "swift-multiplatform") }
    + ["SwiftMultiplatformNavigation", "SwiftMultiplatformNavigationUI"].map { .product(name: $0, package: "swift-multiplatform-navigation") }
    + [.product(name: "SwiftMultiplatformVideo", package: "swift-multiplatform-video"), .product(name: "SwiftMultiplatformVideoMpv", package: "swift-multiplatform-video", condition: .when(platforms: [.linux])), .product(name: "SwiftMultiplatformPlatformBridge", package: "swift-multiplatform-platform"), .product(name: "SwiftMultiplatformLocation", package: "swift-multiplatform-platform"), .product(name: "SwiftMultiplatformBluetooth", package: "swift-multiplatform-platform"), .product(name: "SwiftMultiplatformCapture", package: "swift-multiplatform-platform"), .product(name: "SwiftMultiplatformStorage", package: "swift-multiplatform-storage"),
       .product(name: "SwiftMultiplatformHttp", package: "swift-multiplatform-http"), .product(name: "TileUI", package: "tile")]
    // The page "Linux styles" needs the module of the desktops' looks, which only Linux has.
    + (platform == "linux" ? [.product(name: "SwiftMultiplatformLinuxStyles", package: "swift-multiplatform")] : [])

let ui = Target.Dependency.product(name: "SwiftMultiplatform", package: "swift-multiplatform")
let uis = [ui] + designs.map { .product(name: $0, package: "swift-multiplatform") }

let package = Package(
    name: "TestApp",
    platforms: [.iOS(.v17), .tvOS(.v17), .macOS(.v14)],
    dependencies: [local == nil ? .package(path: "..") : library("swift-multiplatform"), library("swift-multiplatform-navigation"), library("swift-multiplatform-video"), library("swift-multiplatform-platform"), library("swift-multiplatform-storage"),
                   library("swift-multiplatform-http"), library("tile")] + (hasDatabase ? [library("grdb-sq")] : []),
    targets: [
        module("SharedApp", "source/app", parts + (hasDatabase ? ["GRDBSq", "GRDBSqState"].map { .product(name: $0, package: "grdb-sq") } : []),
               // Not canImport: that also finds what an earlier build with the database left behind.
               without: hasDatabase ? [] : ["Database"], defines: hasDatabase ? ["HAS_DATABASE"] : [],
               plugins: hasDatabase ? [.plugin(name: "SQLCodegenPlugin", package: "grdb-sq")] : []),
    ],
    swiftLanguageModes: [.v5]
)

// The starts.
switch platform {
case "android":
    package.products = [.library(name: "TestApp", type: .dynamic, targets: ["AndroidApp"])]
    package.targets.append(.target(name: "AndroidApp", dependencies: ["SharedApp"] + uis, path: "platform/android/swift"))
case "linux":
    package.products = [.executable(name: "TestApp-linux", targets: ["LinuxApp"])]
    package.targets.append(.executableTarget(name: "LinuxApp", dependencies: ["SharedApp"] + uis, path: "platform/linux"))
    // Draws the app's pages with Skia, without a window: layout by window size, dark mode, what a frame costs.
    package.targets.append(.testTarget(name: "SharedAppTests", dependencies: ["SharedApp", .product(name: "SwiftMultiplatformRuntime", package: "swift-multiplatform")] + uis, path: "tests/SharedAppTests"))
default: break
}
