// The part of XCTest the unit tests use, for the test app. The Swift SDK's own XCTest comes only for a dynamically linked
// Foundation, which an app does not have, and its Foundation types would clash with SwiftMultiplatformFoundation's.
#if os(Android)
import Android
#else
import Glibc
#endif
// Apple's XCTest brings Foundation along, and the test files count on it.
@_exported import struct SwiftMultiplatformFoundation.Locale
@_exported import struct SwiftMultiplatformFoundation.URL
@_exported import struct SwiftMultiplatformFoundation.Date
@_exported import struct SwiftMultiplatformFoundation.Data
@_exported import class SwiftMultiplatformFoundation.NSLock
@_exported import Dispatch

/// What failed in the test that is running, for the runner to read and clear.
nonisolated(unsafe) public var XCTestFailures: [String] = []

public func XCTFail(_ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
    XCTestFailures.append("\("\(file)".split(separator: "/").last ?? ""):\(line): \(message.isEmpty ? "failed" : message)")
}

public struct XCTSkip: Error {
    public let message: String
    public init(_ message: String = "") { self.message = message }
}
public func XCTSkipIf(_ condition: @autoclosure () throws -> Bool, _ message: String = "") throws { if try condition() { throw XCTSkip(message) } }
public func XCTSkipUnless(_ condition: @autoclosure () throws -> Bool, _ message: String = "") throws { if try !condition() { throw XCTSkip(message) } }

private func check(_ what: String, _ message: () -> String, _ file: StaticString, _ line: UInt, _ wrong: () throws -> String?) {
    do {
        guard let found = try wrong() else { return }
        let m = message()
        XCTFail("\(what) failed: \(found)\(m.isEmpty ? "" : " - \(m)")", file: file, line: line)
    } catch { XCTFail("\(what) threw \(error)", file: file, line: line) }
}

public func XCTAssert(_ e: @autoclosure () throws -> Bool, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    check("XCTAssert", message, file, line) { try e() ? nil : "false" }
}
public func XCTAssertTrue(_ e: @autoclosure () throws -> Bool, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    check("XCTAssertTrue", message, file, line) { try e() ? nil : "false" }
}
public func XCTAssertFalse(_ e: @autoclosure () throws -> Bool, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    check("XCTAssertFalse", message, file, line) { try e() ? "true" : nil }
}
public func XCTAssertNil(_ e: @autoclosure () throws -> Any?, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    check("XCTAssertNil", message, file, line) { try e().map { "\($0)" } }
}
public func XCTAssertNotNil(_ e: @autoclosure () throws -> Any?, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    check("XCTAssertNotNil", message, file, line) { try e() == nil ? "nil" : nil }
}
public func XCTAssertEqual<T: Equatable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    check("XCTAssertEqual", message, file, line) { let x = try a(), y = try b(); return x == y ? nil : "(\"\(x)\") is not equal to (\"\(y)\")" }
}
public func XCTAssertEqual<T: FloatingPoint>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T, accuracy: T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    check("XCTAssertEqual", message, file, line) { let x = try a(), y = try b(); return x == y || abs(x - y) <= accuracy ? nil : "(\"\(x)\") is not equal to (\"\(y)\") +/- (\"\(accuracy)\")" }
}
public func XCTAssertNotEqual<T: Equatable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    check("XCTAssertNotEqual", message, file, line) { let x = try a(), y = try b(); return x != y ? nil : "(\"\(x)\") is equal to (\"\(y)\")" }
}
public func XCTAssertNotEqual<T: FloatingPoint>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T, accuracy: T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    check("XCTAssertNotEqual", message, file, line) { let x = try a(), y = try b(); return abs(x - y) > accuracy ? nil : "(\"\(x)\") is equal to (\"\(y)\") +/- (\"\(accuracy)\")" }
}
private func compare<T: Comparable>(_ what: String, _ a: () throws -> T, _ b: () throws -> T, _ holds: (T, T) -> Bool, _ words: String, _ message: () -> String, _ file: StaticString, _ line: UInt) {
    check(what, message, file, line) { let x = try a(), y = try b(); return holds(x, y) ? nil : "(\"\(x)\") is \(words) (\"\(y)\")" }
}
public func XCTAssertGreaterThan<T: Comparable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    compare("XCTAssertGreaterThan", a, b, >, "not greater than", message, file, line)
}
public func XCTAssertGreaterThanOrEqual<T: Comparable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    compare("XCTAssertGreaterThanOrEqual", a, b, >=, "less than", message, file, line)
}
public func XCTAssertLessThan<T: Comparable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    compare("XCTAssertLessThan", a, b, <, "not less than", message, file, line)
}
public func XCTAssertLessThanOrEqual<T: Comparable>(_ a: @autoclosure () throws -> T, _ b: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    compare("XCTAssertLessThanOrEqual", a, b, <=, "greater than", message, file, line)
}
public func XCTAssertThrowsError<T>(_ e: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line, _ errorHandler: (Error) -> Void = { _ in }) {
    do { _ = try e(); let m = message(); XCTFail("XCTAssertThrowsError failed: did not throw\(m.isEmpty ? "" : " - \(m)")", file: file, line: line) }
    catch { errorHandler(error) }
}
public func XCTAssertNoThrow<T>(_ e: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {
    check("XCTAssertNoThrow", message, file, line) { _ = try e(); return nil }
}
private struct XCTUnwrapFailed: Error {}
public func XCTUnwrap<T>(_ e: @autoclosure () throws -> T?, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) throws -> T {
    if let value = try e() { return value }
    let m = message()
    XCTFail("XCTUnwrap failed: nil\(m.isEmpty ? "" : " - \(m)")", file: file, line: line)
    throw XCTUnwrapFailed()
}

public final class XCTestExpectation {
    public let description: String
    public private(set) var fulfilled = 0
    public var expectedFulfillmentCount = 1
    public var isInverted = false
    init(_ description: String) { self.description = description }
    public func fulfill() { fulfilled += 1 }
    var isMet: Bool { fulfilled >= expectedFulfillmentCount }
}

// The little of Foundation that the tests use to let the main queue run.
public typealias TimeInterval = Double
public extension Date {
    init(timeIntervalSinceNow: TimeInterval) { self = Date() + timeIntervalSinceNow }
    static func + (d: Date, s: TimeInterval) -> Date { d.addingTimeInterval(s) }
}
public struct RunLoop {
    public static let main = RunLoop()
    public func run(until date: Date) {
        repeat { drainMainQueue(nil); usleep(250) } while Date() < date
    }
}

@_silgen_name("_dispatch_main_queue_callback_4CF") private func drainMainQueue(_ msg: UnsafeMutableRawPointer?)

private func seconds() -> Double {
    var t = timespec()
    clock_gettime(CLOCK_MONOTONIC, &t)
    return Double(t.tv_sec) + Double(t.tv_nsec) / 1e9
}

open class XCTestCase {
    public required init() {}
    open func setUp() {}
    open func setUpWithError() throws {}
    open func tearDown() {}
    open func tearDownWithError() throws {}
    public var teardownBlocks: [() throws -> Void] = []
    public func addTeardownBlock(_ block: @escaping () throws -> Void) { teardownBlocks.append(block) }

    public func expectation(description: String) -> XCTestExpectation { XCTestExpectation(description) }
    /// Runs the main queue until all are fulfilled; the test runs outside any of its blocks.
    public func wait(for expectations: [XCTestExpectation], timeout: Double, file: StaticString = #filePath, line: UInt = #line) {
        let end = seconds() + timeout
        while seconds() < end, expectations.contains(where: { $0.isInverted || !$0.isMet }) { drainMainQueue(nil); usleep(1000) }
        for e in expectations where e.isMet == e.isInverted {
            XCTFail("\(e.isInverted ? "Fulfilled inverted expectation" : "Exceeded timeout waiting for expectation"): \(e.description)", file: file, line: line)
        }
    }
}

// MARK: - The rest of Foundation that the packages' tests use

/// The app's own folder for what may go.
public func NSTemporaryDirectory() -> String {
    #if os(Android)
    // The process is called as the package.
    let file = open("/proc/self/cmdline", O_RDONLY)
    defer { close(file) }
    var bytes = [UInt8](repeating: 0, count: 256)
    let count = max(0, read(file, &bytes, bytes.count))
    return "/data/data/\(String(decoding: bytes[..<count].prefix { $0 != 0 }, as: UTF8.self))/cache/"
    #else
    return "/tmp/"
    #endif
}

public struct FileError: Error { public let path: String, code: Int32 }

public final class FileManager: Sendable {
    public static let `default` = FileManager()
    public func fileExists(atPath path: String) -> Bool { access(path, F_OK) == 0 }
    /// A file, or a folder with all that is in it.
    public func removeItem(atPath path: String) throws {
        var s = stat()
        guard lstat(path, &s) == 0 else { throw FileError(path: path, code: errno) }
        if s.st_mode & S_IFMT == S_IFDIR { for name in names(in: path) { try removeItem(atPath: path + "/" + name) } }
        guard remove(path) == 0 else { throw FileError(path: path, code: errno) }
    }
    public func createDirectory(atPath path: String, withIntermediateDirectories: Bool) throws {
        if withIntermediateDirectories, let cut = path.lastIndex(of: "/"), cut != path.startIndex, !fileExists(atPath: String(path[..<cut])) {
            try createDirectory(atPath: String(path[..<cut]), withIntermediateDirectories: true)
        }
        guard mkdir(path, 0o755) == 0 || withIntermediateDirectories && errno == EEXIST else { throw FileError(path: path, code: errno) }
    }
    private func names(in path: String) -> [String] {
        guard let folder = opendir(path) else { return [] }
        defer { closedir(folder) }
        var out: [String] = []
        while let entry = readdir(folder) {
            let name = withUnsafePointer(to: &entry.pointee.d_name) { $0.withMemoryRebound(to: CChar.self, capacity: 256) { String(cString: $0) } }
            if name != ".", name != ".." { out.append(name) }
        }
        return out
    }
}

public extension Data {
    init(contentsOf url: URL) throws {
        let path = url.path, fd = open(path, O_RDONLY)
        guard fd >= 0 else { throw FileError(path: path, code: errno) }
        defer { close(fd) }
        var all: [UInt8] = [], part = [UInt8](repeating: 0, count: 65536)
        while case let n = read(fd, &part, part.count), n > 0 { all += part[..<n] }
        self.init(all)
    }
}
