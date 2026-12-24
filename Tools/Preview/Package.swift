// swift-tools-version:6.0
// The preview command line tool, a package of its own so that apps using Swift Multiplatform don't build it.
import PackageDescription

let package = Package(
    name: "Preview",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "preview", targets: ["preview"])],
    dependencies: [
        // The same requirement as the main package, whose macros already depend on it.
        .package(url: "https://github.com/swiftlang/swift-syntax.git", "600.0.0"..<"700.0.0"),
    ],
    targets: [
        // What needs no simulator: finding previews, building the entry, reading compiler errors, the messages between tool and host.
        .target(name: "PreviewCore", dependencies: [.product(name: "SwiftSyntax", package: "swift-syntax"),
                                                    .product(name: "SwiftParser", package: "swift-syntax")]),
        .executableTarget(name: "preview", dependencies: ["PreviewCore"]),
        .testTarget(name: "PreviewCoreTests", dependencies: ["PreviewCore"]),
    ],
    swiftLanguageModes: [.v5]
)
