// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Trial",
    products: [.library(name: "Trial", type: .dynamic, targets: ["Trial"])],
    targets: [.target(name: "Trial")]
)
