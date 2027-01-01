// swift-tools-version:6.0
import PackageDescription

// The unit tests of MacTestApp/UnitTests in an Android app, to run on a phone: see README.md.
let local = Context.environment["SWIFT_MULTIPLATFORM_LOCAL"]
let library: Package.Dependency = local.map { .package(path: "\($0)/swift-multiplatform") } ?? .package(path: "../..")

// UITESTS_PACKAGES="http storage platform": the tests of those packages in place of the unit tests, for what of them needs an Android app.
let products = ["http": ["SwiftMultiplatformHttp"], "storage": ["SwiftMultiplatformStorage"], "platform": ["SwiftMultiplatformPlatformBridge"],
                "video": ["SwiftMultiplatformVideo", "SwiftMultiplatformVideoTv"]]
let packages = (Context.environment["UITESTS_PACKAGES"] ?? "").split(separator: " ").map { (package: "swift-multiplatform-\($0)", products: products[String($0)]!) }

#if os(Linux)
// A program: `swift build` there makes what run-linux.sh starts.
let product = Product.executable(name: "UiTests", targets: ["UiTests"])
#else
let product = Product.library(name: "UiTests", type: .dynamic, targets: ["UiTests"])
#endif
let runnerDependencies: [Target.Dependency] = ["XCTest"] + ["SwiftMultiplatform", "SwiftMultiplatformRuntime", "SwiftMultiplatformFoundation", "SwiftMultiplatformMaterial3", "SwiftMultiplatformCupertino", "SwiftMultiplatformGlass"]
    .map { .product(name: $0, package: "swift-multiplatform") } + packages.flatMap { p in p.products.map { .product(name: $0, package: p.package) } }
// As Xcode builds tests. The library stays optimized, as an app has it.
let runnerSettings: [SwiftSetting] = [.unsafeFlags(["-Onone"]), .define("DEBUG")]
#if os(Linux)
let runner = Target.executableTarget(name: "UiTests", dependencies: runnerDependencies, path: "runner", swiftSettings: runnerSettings)
#else
let runner = Target.target(name: "UiTests", dependencies: runnerDependencies, path: "runner", swiftSettings: runnerSettings)
#endif

let package = Package(
    name: "UiTests",
    products: [product],
    dependencies: [library] + packages.map { .package(path: "\(local!)/\($0.package)") },
    targets: [
        // Named as the SDK's module, which the test files import: it has none for a static Foundation.
        .target(name: "XCTest", dependencies: [.product(name: "SwiftMultiplatformFoundation", package: "swift-multiplatform")], path: "xctest"),
        runner,
    ],
    swiftLanguageModes: [.v5]
)
