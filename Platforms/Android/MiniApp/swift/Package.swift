// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Mini",
    platforms: [.macOS(.v14)],
    products: [.library(name: "Mini", type: .dynamic, targets: ["Mini"])],
    dependencies: [.package(name: "SwiftMultiplatform", path: "../../../..")],
    targets: [.target(name: "Mini", dependencies: ["SwiftMultiplatform", "SwiftMultiplatformMaterial3", "SwiftMultiplatformCupertino", "SwiftMultiplatformGlass", "SwiftMultiplatformTvMaterial"].map { .product(name: $0, package: "SwiftMultiplatform") })],
    swiftLanguageModes: [.v5]
)
