// swift-tools-version:6.0
import PackageDescription

// The unit tests of MacTestApp/UnitTests in an Android app, to run on a phone: see README.md.
let local = Context.environment["SWIFT_MULTIPLATFORM_LOCAL"]
let library: Package.Dependency = local.map { .package(path: "\($0)/swift-multiplatform") } ?? .package(path: "../..")

let package = Package(
    name: "UiTests",
    products: [.library(name: "UiTests", type: .dynamic, targets: ["UiTests"])],
    dependencies: [library],
    targets: [
        // Named as the SDK's module, which the test files import: it has none for a static Foundation.
        .target(name: "XCTest", dependencies: [.product(name: "SwiftMultiplatformFoundation", package: "swift-multiplatform")], path: "xctest"),
        .target(name: "UiTests", dependencies: ["XCTest"] + ["SwiftMultiplatform", "SwiftMultiplatformRuntime", "SwiftMultiplatformFoundation"]
            .map { .product(name: $0, package: "swift-multiplatform") }, path: "runner",
                // As Xcode builds tests. The library stays optimized, as an app has it.
                swiftSettings: [.unsafeFlags(["-Onone"]), .define("DEBUG")]),
    ],
    swiftLanguageModes: [.v5]
)
