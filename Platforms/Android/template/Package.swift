// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "__PRODUCT__",
    platforms: [.macOS(.v14)],
    products: [.library(name: "__PRODUCT__", type: .dynamic, targets: ["__PRODUCT__"])],
    dependencies: [.package(name: "MetalCompose", path: "__LIBRARY__")],
    targets: [.target(name: "__PRODUCT__", dependencies: [.product(name: "MetalCompose", package: "MetalCompose")],
                      // Only what Android calls stays visible, so the linker can drop everything unused.
                      linkerSettings: [.unsafeFlags(["-Xlinker", "--gc-sections", "-Xlinker", "--version-script=__LIBRARY__/Platforms/Android/exports.map"])])],
    swiftLanguageModes: [.v5]
)
