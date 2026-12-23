// swift-tools-version:6.1
import Foundation
import PackageDescription

// Tile, the image loader, is a package of its own. When its folder is next to MetalCompose's, the test app gets the page "Network images".
let tilePath = Context.environment["TILE_PATH"] ?? Context.packageDirectory + "/../../../../../Tile"
let hasTile = FileManager.default.fileExists(atPath: tilePath + "/Package.swift")

// ComposeDatabase brings Foundation into the app. Without it nothing does, so Tile does without it too.
let databasePath = Context.environment["COMPOSEDATABASE_PATH"] ?? Context.packageDirectory + "/../../../../../ComposeDatabase"
let hasDatabase = FileManager.default.fileExists(atPath: databasePath + "/Android/compose-android.flags")
let tileTraits: Set<Package.Dependency.Trait> = hasDatabase || Context.environment["TILE_FOUNDATION"] != nil ? [.defaults] : []

let package = Package(
    name: "TestApp",
    platforms: [.macOS(.v14)],
    products: [.library(name: "TestApp", type: .dynamic, targets: ["TestApp"])],
    dependencies: [.package(name: "MetalCompose", path: "../../..")] + (hasTile ? [.package(name: "Tile", path: tilePath, traits: tileTraits)] : []),
    targets: [.target(name: "TestApp", dependencies: ["MetalCompose", "ComposeNavigation", "ComposeNavigationUI", "ComposePlatformBridge", "ComposeStorage", "ComposeHttp", "ComposePlayer"]
                          .map { .product(name: $0, package: "MetalCompose") } + (hasTile ? [.product(name: "TileCompose", package: "Tile")] : []),
                      // Only what Android calls stays visible, so the linker can drop everything unused.
                      linkerSettings: [.unsafeFlags(["-Xlinker", "--gc-sections", "-Xlinker", "--version-script=\(Context.packageDirectory)/../exports.map"])])],
    swiftLanguageModes: [.v5]
)
