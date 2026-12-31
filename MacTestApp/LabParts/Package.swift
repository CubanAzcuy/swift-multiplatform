// swift-tools-version:6.0
import PackageDescription

// All that the lab app shows, as one product: with several, Xcode puts one copy of the UI in the app and another in a framework for its tests, each
// with its own state. The library is this repo, whose folder has to be called swift-multiplatform; the others are beside it, in the folder
// SWIFT_MULTIPLATFORM_LOCAL, or on GitHub.
let local = Context.environment["SWIFT_MULTIPLATFORM_LOCAL"]
func library(_ repo: String) -> Package.Dependency {
    local.map { .package(path: "\($0)/\(repo)") } ?? .package(url: "https://github.com/CubanAzcuy/\(repo).git", branch: "main")
}
let package = Package(
    name: "LabParts",
    platforms: [.iOS("17.4"), .tvOS("17.4"), .macOS("14.4")],
    products: [.library(name: "LabParts", targets: ["LabParts"])],
    dependencies: [local == nil ? .package(path: "../..") : library("swift-multiplatform"), library("swift-multiplatform-navigation"), library("swift-multiplatform-video"),
                   library("swift-multiplatform-platform")],
    targets: [.target(name: "LabParts", dependencies: [
        .product(name: "SwiftMultiplatform", package: "swift-multiplatform"), .product(name: "SwiftMultiplatformRuntime", package: "swift-multiplatform"),
        .product(name: "SwiftMultiplatformCupertino", package: "swift-multiplatform"), .product(name: "SwiftMultiplatformMaterial3", package: "swift-multiplatform"),
        .product(name: "SwiftMultiplatformGlass", package: "swift-multiplatform"),
        .product(name: "SwiftMultiplatformNavigation", package: "swift-multiplatform-navigation"), .product(name: "SwiftMultiplatformNavigationUI", package: "swift-multiplatform-navigation"),
        .product(name: "SwiftMultiplatformVideo", package: "swift-multiplatform-video"), .product(name: "SwiftMultiplatformPlatformBridge", package: "swift-multiplatform-platform"), .product(name: "SwiftMultiplatformLocation", package: "swift-multiplatform-platform"), .product(name: "SwiftMultiplatformBluetooth", package: "swift-multiplatform-platform"), .product(name: "SwiftMultiplatformCapture", package: "swift-multiplatform-platform"),
    ])]
)
