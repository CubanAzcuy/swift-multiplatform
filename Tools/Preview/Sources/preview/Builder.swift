import Foundation
import PreviewCore

/// Builds the package once for the simulator, and the preview program around its object files. Compiles single files against that build.
struct Builder {
    static let bundleID = "dev.swiftmultiplatform.preview"
    static let modules = ["SwiftMultiplatformRuntime", "SwiftMultiplatform", "SwiftMultiplatformPlayer", "SwiftMultiplatformNavigation", "SwiftMultiplatformNavigationUI", "SwiftMultiplatformPlatformBridge"]

    let options: Options
    let package: URL
    let directory: URL

    var derived: URL { directory.appendingPathComponent("derived") }
    var products: URL { derived.appendingPathComponent("Build/Products/Debug-iphonesimulator") }
    var macros: URL { derived.appendingPathComponent("Build/Products/Debug/SwiftMultiplatformMacros") }
    var app: URL { directory.appendingPathComponent("Preview.app") }
    /// Changes with every build, so that a preview program from an older one is started again.
    var stampFile: URL { directory.appendingPathComponent("stamp") }
    var stamp: String { (try? String(contentsOf: stampFile, encoding: .utf8)) ?? "" }
    /// Built, and with the code asked for by `--link`, which is part of the preview program.
    var isBuilt: Bool {
        !stamp.isEmpty && FileManager.default.fileExists(atPath: app.appendingPathComponent("Preview").path)
            && (options.links.isEmpty || stamp.split(separator: "\n").dropFirst().map(String.init) == options.links)
    }

    #if arch(arm64)
    static let arch = "arm64"
    #else
    static let arch = "x86_64"
    #endif
    static var target: String { "\(arch)-apple-ios17.0-simulator" }

    init(_ options: Options) throws {
        self.options = options
        // The tool lives in <package>/Tools/Preview/Sources/preview.
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        package = options.package.map { URL(fileURLWithPath: $0) } ?? root
        guard FileManager.default.fileExists(atPath: package.appendingPathComponent("Package.swift").path) else {
            throw Failure(message: "No Swift Multiplatform package in \(package.path). Give it with --package.")
        }
        directory = options.buildDir.map { URL(fileURLWithPath: $0) } ?? package.appendingPathComponent(".build/preview")
    }

    func sdk() throws -> String {
        try checked(["xcrun", "--sdk", "iphonesimulator", "--show-sdk-path"], errors: false).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func build() throws {
        let fm = FileManager.default
        try? fm.removeItem(at: stampFile)
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        print("Building \(package.lastPathComponent) for the simulator...")
        try checked(["xcodebuild", "-scheme", "LabParts", "-destination", "generic/platform=iOS Simulator",
                     "-derivedDataPath", derived.path, "-jobs", "3", "-skipMacroValidation", "-quiet",
                     "ARCHS=\(Self.arch)", "build"], in: package.appendingPathComponent("MacTestApp/LabParts").path)
        print("Building the preview program...")
        try? fm.removeItem(at: app)
        try fm.createDirectory(at: app, withIntermediateDirectories: true)
        var link = ["xcrun", "--sdk", "iphonesimulator", "swiftc", "-sdk", try sdk(), "-target", Self.target, "-swift-version", "5",
                    "-parse-as-library", "-module-name", "Preview", "-I", products.path,
                    package.appendingPathComponent("Tools/Preview/Host/Host.swift").path]
        link += Self.modules.map { products.appendingPathComponent("\($0).o").path }
        for l in options.links { link += l.hasSuffix(".a") ? ["-Xlinker", "-force_load", "-Xlinker", l] : [l] }
        // The loaded files find the library's symbols in the program, so there is one copy of it.
        link += ["-Xlinker", "-export_dynamic", "-o", app.appendingPathComponent("Preview").path]
        try checked(link)
        let info: [String: Any] = [
            "CFBundleIdentifier": Self.bundleID, "CFBundleName": "Preview", "CFBundleExecutable": "Preview", "CFBundlePackageType": "APPL",
            "CFBundleShortVersionString": "1", "CFBundleVersion": "1", "MinimumOSVersion": "17.0", "LSRequiresIPhoneOS": true,
            "UIDeviceFamily": [1, 2], "UILaunchScreen": [String: Any](),
            "UIApplicationSceneManifest": ["UIApplicationSupportsMultipleScenes": false, "UISceneConfigurations": [String: Any]()],
        ]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(to: app.appendingPathComponent("Info.plist"))
        try checked(["codesign", "--force", "--sign", "-", app.path])
        try (["\(Date().timeIntervalSince1970)"] + options.links).joined(separator: "\n").write(to: stampFile, atomically: true, encoding: .utf8)
    }

    /// Compiles one file and its entry into `library`. A new `unique` each time gives the file's types and functions new symbol names,
    /// so that old and new code don't mix; the module's name, which the keys of `remember` are made from, stays.
    func compile(_ file: String, into library: URL, symbol: String, unique: String, folder: URL) throws {
        guard let source = try? String(contentsOfFile: file, encoding: .utf8) else { throw Failure(message: "\(file): error: can't read this file") }
        let functions = PreviewScanner.scan(source)
        guard !functions.isEmpty else { throw Failure(message: "\(file):1:1: error: no @Preview function in this file") }
        // The copy keeps the file's name, which the keys of `remember` contain. A folder for each running tool: two may watch files of one name.
        let copies = folder.appendingPathComponent("source-\(getpid())")
        try FileManager.default.createDirectory(at: copies, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: copies) }
        let generated = copies.appendingPathComponent((file as NSString).lastPathComponent)
        try PreviewEntry.source(for: source, path: file, functions: functions, symbol: symbol, imports: options.imports)
            .write(to: generated, atomically: true, encoding: .utf8)
        var command = ["xcrun", "--sdk", "iphonesimulator", "swiftc", "-sdk", try sdk(), "-target", Self.target, "-swift-version", "5",
                       "-emit-library", "-parse-as-library", "-module-name", "SMPreview", "-Xfrontend", "-module-abi-name", "-Xfrontend", unique,
                       "-DDEBUG", "-Onone", "-diagnostic-style=llvm", "-I", products.path,
                       "-load-plugin-executable", "\(macros.path)#SwiftMultiplatformMacros"]
        for p in options.modulePaths { command += ["-I", p] }
        command += ["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup", generated.path, "-o", library.path]
        let r = try shell(command)
        guard r.status == 0 else { throw Failure(message: Diagnostics.report(r.output, file: file, source: source)) }
    }
}
