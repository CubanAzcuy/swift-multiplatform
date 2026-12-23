// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "TestApp",
    platforms: [.macOS(.v14)],
    products: [.library(name: "TestApp", type: .dynamic, targets: ["TestApp"])],
    dependencies: [.package(name: "MetalCompose", path: "../../..")],
    targets: [.target(name: "TestApp", dependencies: [.product(name: "MetalCompose", package: "MetalCompose")],
                      // Only what Android calls stays visible, so the linker can drop everything unused.
                      linkerSettings: [.unsafeFlags(["-Xlinker", "--gc-sections", "-Xlinker", "--version-script=\(Context.packageDirectory)/../exports.map"])])],
    swiftLanguageModes: [.v5]
)
