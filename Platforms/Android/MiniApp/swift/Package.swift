// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Mini",
    platforms: [.macOS(.v14)],
    products: [.library(name: "Mini", type: .dynamic, targets: ["Mini"])],
    dependencies: [.package(name: "SwiftMultiplatform", path: "../../../..")],
    targets: [.target(name: "Mini", dependencies: [.product(name: "SwiftMultiplatform", package: "SwiftMultiplatform")],
                      // Only what Android calls stays visible, so the linker can drop everything unused.
                      linkerSettings: [.unsafeFlags(["-Xlinker", "--gc-sections", "-Xlinker", "--version-script=\(Context.packageDirectory)/../../exports.map"])])],
    swiftLanguageModes: [.v5]
)
