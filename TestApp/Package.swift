// swift-tools-version:6.0
import Foundation
import PackageDescription

// One app for every platform: the screens in Sources/Shared, and a thin start for each platform. docs/multiplatform/APP_FOLDERS.md
let library = Context.environment["METALCOMPOSE_DIR"] ?? "\(Context.packageDirectory)/.."
// Tile, the image loader, is a package of its own. When its folder is next to MetalCompose's, the test app gets the page "Network images".
let tilePath = Context.packageDirectory + "/../../../Tile"
let hasTile = FileManager.default.fileExists(atPath: tilePath + "/Package.swift")

let parts: [Target.Dependency] = ["MetalCompose", "MetalComposeRuntime", "ComposeNavigation", "ComposeNavigationUI", "ComposePlatformBridge", "ComposeStorage", "ComposeHttp", "ComposePlayer"]
    .map { .product(name: $0, package: "MetalCompose") }

let package = Package(
    name: "TestApp",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "TestApp", type: .dynamic, targets: ["AndroidApp"]),
        .executable(name: "TestApp-linux", targets: ["LinuxApp"]),
    ],
    dependencies: [.package(name: "MetalCompose", path: library)] + (hasTile ? [.package(name: "Tile", path: tilePath)] : []),
    targets: [
        .target(name: "Shared", dependencies: parts + (hasTile ? [.product(name: "TileCompose", package: "Tile")] : [])),
        .target(name: "AndroidApp", dependencies: ["Shared", .product(name: "MetalCompose", package: "MetalCompose")], path: "Sources/Android",
                // Only what Android calls stays visible, so the linker can drop everything unused.
                linkerSettings: [.unsafeFlags(["-Xlinker", "--gc-sections", "-Xlinker", "--version-script=\(library)/Platforms/Android/exports.map"],
                                              .when(platforms: [.android]))]),
        .executableTarget(name: "LinuxApp", dependencies: ["Shared", .product(name: "MetalCompose", package: "MetalCompose")], path: "Sources/Linux"),
    ],
    swiftLanguageModes: [.v5]
)
