import Foundation

/// Runs a program and gives its status and output (both streams together).
@discardableResult
func shell(_ arguments: [String], in directory: String? = nil) throws -> (status: Int32, output: String) {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    p.arguments = arguments
    if let directory { p.currentDirectoryURL = URL(fileURLWithPath: directory) }
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = pipe
    try p.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return (p.terminationStatus, String(decoding: data, as: UTF8.self))
}

/// As `shell`, and fails with the end of the output when the program does.
@discardableResult
func checked(_ arguments: [String], in directory: String? = nil) throws -> String {
    let r = try shell(arguments, in: directory)
    guard r.status == 0 else {
        throw Failure(message: "\(arguments.prefix(3).joined(separator: " ")) failed:\n" + r.output.split(separator: "\n").suffix(40).joined(separator: "\n"))
    }
    return r.output
}
