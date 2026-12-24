import Foundation

public struct Options: Equatable {
    public enum Command: String { case once, watch, build, stop }
    public struct Invalid: Error, Equatable { public let message: String }

    public var command: Command = .once
    public var file: String?
    public var out: String?
    public var device: String?
    public var width = 402.0, height = 874.0
    public var package: String?
    public var buildDir: String?
    public var modulePaths: [String] = []
    public var imports: [String] = []
    public var links: [String] = []

    public init() {}

    /// The command line without the program's name. Paths are made absolute against `directory`.
    public static func parse(_ arguments: [String], environment: [String: String] = [:],
                             directory: String = FileManager.default.currentDirectoryPath) throws -> Options {
        var o = Options()
        var rest = arguments[...]
        func absolute(_ p: String) -> String {
            URL(fileURLWithPath: p, relativeTo: URL(fileURLWithPath: directory, isDirectory: true)).standardizedFileURL.path
        }
        guard let first = rest.popFirst(), let command = Command(rawValue: first) else { throw Invalid(message: "Give a command: once, watch, build or stop.") }
        o.command = command
        o.device = environment["SM_PREVIEW_DEVICE"]
        o.buildDir = environment["SM_PREVIEW_BUILD_DIR"].map(absolute)
        while let a = rest.popFirst() {
            func value() throws -> String {
                guard let v = rest.popFirst() else { throw Invalid(message: "\(a) needs a value.") }
                return v
            }
            switch a {
            case "--out": o.out = absolute(try value())
            case "--device": o.device = try value()
            case "--package": o.package = absolute(try value())
            case "--build-dir": o.buildDir = absolute(try value())
            case "--module-path": o.modulePaths.append(absolute(try value()))
            case "--import": o.imports.append(try value())
            case "--link": o.links.append(absolute(try value()))
            case "--size":
                let parts = try value().split(separator: "x").compactMap { Double($0) }
                guard parts.count == 2, parts[0] >= 1, parts[1] >= 1 else { throw Invalid(message: "--size is <width>x<height>, such as 402x874.") }
                o.width = parts[0]; o.height = parts[1]
            default:
                guard !a.hasPrefix("--"), o.file == nil else { throw Invalid(message: "Unknown argument \(a).") }
                o.file = absolute(a)
            }
        }
        switch command {
        case .once:
            guard o.file != nil, o.out != nil else { throw Invalid(message: "once needs a file and --out.") }
        case .watch:
            guard o.file != nil else { throw Invalid(message: "watch needs a file.") }
        case .build, .stop:
            guard o.file == nil else { throw Invalid(message: "\(command.rawValue) takes no file.") }
        }
        return o
    }
}
