// swift-tools-version:6.0
import Foundation
import PackageDescription

// Tile, the image loader, is a package of its own. When its folder is next to MetalCompose's, the test app gets the page "Network images".
let tilePath = Context.packageDirectory + "/../../../../../Tile"
let hasTile = FileManager.default.fileExists(atPath: tilePath + "/Package.swift")

// ComposeDatabase (SQLite through GRDB) is a package of its own too, and its page is "Database". Only a copy that says how
// to build it for Android counts (Android/compose-android.flags, which compose-android reads).
let databasePath = Context.environment["COMPOSEDATABASE_PATH"] ?? Context.packageDirectory + "/../../../../../ComposeDatabase"
let hasDatabase = FileManager.default.fileExists(atPath: databasePath + "/Android/compose-android.flags")

var dependencies: [Package.Dependency] = [.package(name: "MetalCompose", path: "../../..")]
var products: [Target.Dependency] = ["MetalCompose", "ComposeNavigation", "ComposeNavigationUI", "ComposePlatformBridge", "ComposeStorage", "ComposeHttp", "ComposePlayer"].map { .product(name: $0, package: "MetalCompose") }
if hasTile {
    dependencies.append(.package(name: "Tile", path: "../../../../../Tile"))
    products.append(.product(name: "TileCompose", package: "Tile"))
}
if hasDatabase {
    dependencies.append(.package(name: "ComposeDatabase", path: databasePath))
    products += ["ComposeDatabase", "ComposeDatabaseCompose"].map { .product(name: $0, package: "ComposeDatabase") }
}

let package = Package(
    name: "TestApp",
    platforms: [.macOS(.v14)],
    products: [.library(name: "TestApp", type: .dynamic, targets: ["TestApp"])],
    dependencies: dependencies,
    targets: [.target(name: "TestApp", dependencies: products, exclude: hasDatabase ? [] : ["Database"],
                      // Only what Android calls stays visible, so the linker can drop everything unused.
                      linkerSettings: [.unsafeFlags(["-Xlinker", "--gc-sections", "-Xlinker", "--version-script=\(Context.packageDirectory)/../exports.map"])],
                      plugins: hasDatabase ? [.plugin(name: "SQLCodegenPlugin", package: "ComposeDatabase")] : [])],
    swiftLanguageModes: [.v5]
)
