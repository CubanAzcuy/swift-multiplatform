// swift-tools-version:6.0
import Foundation
import PackageDescription

// Tile, the image loader, is a package of its own. When its folder is next to MetalCompose's, the test app gets the page "Network images".
let tilePath = Context.packageDirectory + "/../../../../../Tile"
let hasTile = FileManager.default.fileExists(atPath: tilePath + "/Package.swift")

let package = Package(
    name: "TestApp",
    platforms: [.macOS(.v14)],
    products: [.library(name: "TestApp", type: .dynamic, targets: ["TestApp"])],
    dependencies: [.package(name: "MetalCompose", path: "../../..")] + (hasTile ? [.package(name: "Tile", path: "../../../../../Tile")] : []),
    targets: [.target(name: "TestApp", dependencies: [.product(name: "MetalCompose", package: "MetalCompose"), .product(name: "ComposeNavigation", package: "MetalCompose"),
                                                          .product(name: "ComposeNavigationUI", package: "MetalCompose"),
                                                          .product(name: "ComposePlatformBridge", package: "MetalCompose")] + (hasTile ? [.product(name: "TileCompose", package: "Tile")] : []),
                      // Only what Android calls stays visible, so the linker can drop everything unused.
                      linkerSettings: [.unsafeFlags(["-Xlinker", "--gc-sections", "-Xlinker", "--version-script=\(Context.packageDirectory)/../exports.map"])])],
    swiftLanguageModes: [.v5]
)
