#if os(Android) || os(Linux) || os(WASI)
// What the UI code needs from Foundation, without Foundation itself: on Android it brings 36 MB of ICU data.
// Linux and WebAssembly use the same types, so shared code has one set of names on all.
#if !os(WASI)
@_exported import Dispatch
#endif
#if os(Android)   // Android only
import Android
#elseif os(WASI)
import WASILibc
#else
import Glibc
#endif

public typealias CGFloat = Double

public struct CGPoint: Hashable, Codable, Sendable {
    public var x, y: Double
    @inlinable public init(x: Double, y: Double) { self.x = x; self.y = y }
    @inlinable public init(x: Int, y: Int) { self.x = Double(x); self.y = Double(y) }
    @inlinable public init() { x = 0; y = 0 }
    public static let zero = CGPoint()
}
public struct CGSize: Hashable, Codable, Sendable {
    public var width, height: Double
    @inlinable public init(width: Double, height: Double) { self.width = width; self.height = height }
    @inlinable public init(width: Int, height: Int) { self.width = Double(width); self.height = Double(height) }
    @inlinable public init() { width = 0; height = 0 }
    public static let zero = CGSize()
}
public struct CGVector: Hashable, Codable, Sendable {
    public var dx, dy: Double
    public init(dx: Double, dy: Double) { self.dx = dx; self.dy = dy }
    public static let zero = CGVector(dx: 0, dy: 0)
}
/// Same rules as CoreGraphics: min/max/width/height are of the standardized rectangle.
public struct CGRect: Hashable, Codable, Sendable {
    public var origin: CGPoint, size: CGSize
    @inlinable public init(origin: CGPoint, size: CGSize) { self.origin = origin; self.size = size }
    @inlinable public init(x: Double, y: Double, width: Double, height: Double) { origin = CGPoint(x: x, y: y); size = CGSize(width: width, height: height) }
    @inlinable public init(x: Int, y: Int, width: Int, height: Int) { self.init(x: Double(x), y: Double(y), width: Double(width), height: Double(height)) }
    @inlinable public init() { origin = CGPoint(); size = CGSize() }
    public static let zero = CGRect()
    public static let null = CGRect(x: .infinity, y: .infinity, width: 0.0, height: 0.0)
    public static let infinite = CGRect(x: -.greatestFiniteMagnitude / 2, y: -.greatestFiniteMagnitude / 2, width: .greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
    @inlinable public var width: Double { abs(size.width) }
    @inlinable public var height: Double { abs(size.height) }
    @inlinable public var minX: Double { size.width < 0 ? origin.x + size.width : origin.x }
    @inlinable public var minY: Double { size.height < 0 ? origin.y + size.height : origin.y }
    @inlinable public var maxX: Double { size.width < 0 ? origin.x : origin.x + size.width }
    @inlinable public var maxY: Double { size.height < 0 ? origin.y : origin.y + size.height }
    @inlinable public var midX: Double { origin.x + size.width / 2 }
    @inlinable public var midY: Double { origin.y + size.height / 2 }
    public var isNull: Bool { origin.x == .infinity || origin.y == .infinity }
    public var isEmpty: Bool { isNull || size.width == 0 || size.height == 0 }
    public var isInfinite: Bool { self == .infinite }
    public var standardized: CGRect { CGRect(x: minX, y: minY, width: width, height: height) }
    public var integral: CGRect {
        if isNull { return self }
        let x = minX.rounded(.down), y = minY.rounded(.down)
        return CGRect(x: x, y: y, width: maxX.rounded(.up) - x, height: maxY.rounded(.up) - y)
    }
    public func insetBy(dx: Double, dy: Double) -> CGRect {
        if isNull { return self }
        let w = width - 2 * dx, h = height - 2 * dy
        return w < 0 || h < 0 ? .null : CGRect(x: minX + dx, y: minY + dy, width: w, height: h)
    }
    public func offsetBy(dx: Double, dy: Double) -> CGRect { isNull ? self : CGRect(x: minX + dx, y: minY + dy, width: width, height: height) }
    public func contains(_ p: CGPoint) -> Bool { !isEmpty && p.x >= minX && p.x < maxX && p.y >= minY && p.y < maxY }
    public func contains(_ r: CGRect) -> Bool { union(r) == standardized }
    public func union(_ r: CGRect) -> CGRect {
        if isNull { return r }; if r.isNull { return self }
        let x = Swift.min(minX, r.minX), y = Swift.min(minY, r.minY)
        return CGRect(x: x, y: y, width: Swift.max(maxX, r.maxX) - x, height: Swift.max(maxY, r.maxY) - y)
    }
    public func intersection(_ r: CGRect) -> CGRect {
        if isNull || r.isNull { return .null }
        let x = Swift.max(minX, r.minX), y = Swift.max(minY, r.minY), X = Swift.min(maxX, r.maxX), Y = Swift.min(maxY, r.maxY)
        return X < x || Y < y ? .null : CGRect(x: x, y: y, width: X - x, height: Y - y)
    }
    public func intersects(_ r: CGRect) -> Bool { let i = intersection(r); return !i.isNull && i.width > 0 && i.height > 0 }
}

#if os(WASI)
// One thread: nothing to lock (a build with threads is refused at `Thread` below).
public class NSRecursiveLock: @unchecked Sendable {
    public init() {}
    @inline(__always) public func lock() {}
    @inline(__always) public func unlock() {}
    @inline(__always) public func withLock<R>(_ b: () throws -> R) rethrows -> R { try b() }
}
public final class NSLock: @unchecked Sendable {
    public init() {}
    @inline(__always) public func lock() {}
    @inline(__always) public func unlock() {}
    @inline(__always) public func withLock<R>(_ b: () throws -> R) rethrows -> R { try b() }
}
#else
public class NSRecursiveLock: @unchecked Sendable {
    private let m = UnsafeMutablePointer<pthread_mutex_t>.allocate(capacity: 1)
    public init() {
        var a = pthread_mutexattr_t(); pthread_mutexattr_init(&a); pthread_mutexattr_settype(&a, Int32(PTHREAD_MUTEX_RECURSIVE))
        pthread_mutex_init(m, &a); pthread_mutexattr_destroy(&a)
    }
    deinit { pthread_mutex_destroy(m); m.deallocate() }
    @inline(__always) public func lock() { pthread_mutex_lock(m) }
    @inline(__always) public func unlock() { pthread_mutex_unlock(m) }
    public func withLock<R>(_ b: () throws -> R) rethrows -> R { lock(); defer { unlock() }; return try b() }
}
public final class NSLock: @unchecked Sendable {
    private let m = UnsafeMutablePointer<pthread_mutex_t>.allocate(capacity: 1)
    public init() { pthread_mutex_init(m, nil) }
    deinit { pthread_mutex_destroy(m); m.deallocate() }
    @inline(__always) public func lock() { pthread_mutex_lock(m) }
    @inline(__always) public func unlock() { pthread_mutex_unlock(m) }
    public func withLock<R>(_ b: () throws -> R) rethrows -> R { lock(); defer { unlock() }; return try b() }
}
#endif
open class NSObject { public init() {} }

#if os(WASI)
// WebAssembly without threads (wasip1) has one thread, the main one. A build with threads (wasip1-threads) is os(WASI) too.
#if _runtime(_multithreaded)
#error("SwiftMultiplatform does not support WebAssembly with threads: its locks, Thread.isMainThread and DispatchQueue assume one thread. Build with an SDK without threads (wasm32-unknown-wasip1).")
#endif
public final class Thread {
    public static var isMainThread: Bool { true }
    public static let current = Thread()
    public final class Storage { var d: [String: Any] = [:]; public subscript(_ k: String) -> Any? { get { d[k] } set { d[k] = newValue } } }
    public let threadDictionary = Storage()
}
#else
#if os(Linux)
// Glibc has it, but Swift's module leaves it out.
private let threadID = dlsym(dlopen(nil, RTLD_NOW), "gettid").map { unsafeBitCast($0, to: (@convention(c) () -> pid_t).self) }
/// -1 (no thread's number) where the C library is older than the function.
private func gettid() -> pid_t { threadID?() ?? -1 }
#endif
public final class Thread {
    private static let mainID = getpid()
    /// On Android the process's first thread is the main thread.
    public static var isMainThread: Bool { gettid() == mainID }
    /// Per-thread storage.
    public static var current: Thread {
        if let p = pthread_getspecific(key) { return Unmanaged<Thread>.fromOpaque(p).takeUnretainedValue() }
        let t = Thread(); pthread_setspecific(key, Unmanaged.passRetained(t).toOpaque()); return t
    }
    private static let key: pthread_key_t = {
        var k = pthread_key_t(); pthread_key_create(&k) { Unmanaged<Thread>.fromOpaque($0!).release() }; return k
    }()
    public final class Storage { var d: [String: Any] = [:]; public subscript(_ k: String) -> Any? { get { d[k] } set { d[k] = newValue } } }
    public let threadDictionary = Storage()
}
#endif
/// Android has no notification center; nothing is ever posted.
public struct Notification { public struct Name: Hashable { public init(_ s: String) {} } }
public final class NotificationCenter {
    public static let `default` = NotificationCenter()
    public enum Queue { case main }
    public func addObserver(forName: Notification.Name?, object: Any?, queue: Queue?, using: @escaping (Notification) -> Void) -> AnyObject { self }
    public func removeObserver(_ o: Any) {}
}
public typealias NSObjectProtocol = AnyObject
/// Goes to Android's log, with the tag Swift. `%@` and the like are filled in as they are.
public func NSLog(_ format: String, _ args: Any...) {
    var out = "", rest = args[...], skip = false
    for c in format {
        if skip { skip = c == "l" || c.isNumber || c == "."; if !skip { out += c == "%" ? "%" : rest.popFirst().map { "\($0)" } ?? "" } }
        else if c == "%" { skip = true } else { out.append(c) }
    }
#if os(Android)   // Android only
    __android_log_write(4, "Swift", out)
#else
    fputs(out + "\n", stderr)
#endif
}
#if os(Android)   // Android only
private let logWrite = dlsym(dlopen("liblog.so", RTLD_NOW), "__android_log_write").map {
    unsafeBitCast($0, to: (@convention(c) (Int32, UnsafePointer<CChar>, UnsafePointer<CChar>) -> Int32).self)
}
@discardableResult func __android_log_write(_ priority: Int32, _ tag: UnsafePointer<CChar>, _ text: UnsafePointer<CChar>) -> Int32 { logWrite?(priority, tag, text) ?? -1 }

/// Android throws `print` away. This sends it, and what Swift says before it stops the app, to the log line by line.
public func sendOutputToLog() {
    var ends: [Int32] = [0, 0]
    guard pipe(&ends) == 0 else { return }
    setvbuf(stdout, nil, _IOLBF, 0); setvbuf(stderr, nil, _IONBF, 0)
    dup2(ends[1], 1); dup2(ends[1], 2)
    let from = ends[0]
    var thread = pthread_t()
    pthread_create(&thread, nil, { p in
        let from = Int32(Int(bitPattern: p)); var line: [UInt8] = [], chunk = [UInt8](repeating: 0, count: 4096)
        while true {
            let n = read(from, &chunk, chunk.count)
            if n <= 0 { break }
            for b in chunk[..<n] {
                if b == 10 { __android_log_write(4, "Swift", String(decoding: line, as: UTF8.self)); line.removeAll(keepingCapacity: true) } else { line.append(b) }
            }
        }
        return nil
    }, UnsafeMutableRawPointer(bitPattern: Int(from))!)   // never 0: stdin holds it; NDK 27 takes a pointer that is not optional
    pthread_detach(thread)
}
#endif
public struct NSRange { public var location, length: Int; public init(location: Int, length: Int) { self.location = location; self.length = length } }
/// UTF-16 view of a string with the few NSString calls the text code uses.
public struct NSString {
    let u: [UInt16]
    public var length: Int { u.count }
    public func character(at i: Int) -> UInt16 { u[i] }
    public func substring(with r: NSRange) -> String { String(decoding: u[r.location..<(r.location + r.length)], as: UTF16.self) }
    public init(string s: String) { u = Array(s.utf16) }
}

#if !COMPOSE_FOUNDATION   // else Foundation's own, see Values.swift
// Small stand-ins for the few remaining Foundation value types.
public struct UUID: Hashable, Sendable {
    private let a = UInt64.random(in: .min ... .max), b = UInt64.random(in: .min ... .max)
    public init() {}
    /// Padded, and in Apple's 8-4-4-4-12: without the zeros two ids could read the same.
    public var uuidString: String {
        var s = Array([a, b].map { let h = String($0, radix: 16, uppercase: true); return String(repeating: "0", count: 16 - h.count) + h }.joined())
        for i in [20, 16, 12, 8] { s.insert("-", at: i) }
        return String(s)
    }
}
/// A collection of bytes, so that the usual `prefix`, `first` and `map` work on it as on Foundation's.
@frozen public struct Data: Hashable, Sendable, Codable, RandomAccessCollection, MutableCollection {
    public var bytes: [UInt8]
    public init() { bytes = [] }
    public init(count: Int) { bytes = Array(repeating: 0, count: count) }
    public init<S: Sequence>(_ elements: S) where S.Element == UInt8 { bytes = Array(elements) }
    /// Base64 text, as Foundation's coders write it; an array of numbers, as written before, is read too.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let s = try? c.decode(String.self), let d = Data(base64Encoded: s) { self = d } else { bytes = try c.decode([UInt8].self) }
    }
    public func encode(to encoder: any Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(base64EncodedString()) }
    public var count: Int { bytes.count }
    public var isEmpty: Bool { bytes.isEmpty }
    @inlinable public var startIndex: Int { 0 }
    @inlinable public var endIndex: Int { bytes.count }
    public init(repeating byte: UInt8, count: Int) { bytes = Array(repeating: byte, count: count) }
    @inlinable public subscript(_ i: Int) -> UInt8 { get { bytes[i] } set { bytes[i] = newValue } }
    @inlinable public func withContiguousStorageIfAvailable<R>(_ body: (UnsafeBufferPointer<UInt8>) throws -> R) rethrows -> R? { try bytes.withUnsafeBufferPointer(body) }
    public func dropFirst(_ n: Int = 1) -> Data { Data(bytes.dropFirst(n)) }
    public mutating func append(_ other: Data) { bytes += other.bytes }
    public mutating func append<S: Sequence>(contentsOf elements: S) where S.Element == UInt8 { bytes += elements }
    public mutating func withUnsafeMutableBytes<R>(_ f: (UnsafeMutableRawBufferPointer) throws -> R) rethrows -> R { try bytes.withUnsafeMutableBytes(f) }
    public func withUnsafeBytes<R>(_ f: (UnsafeRawBufferPointer) throws -> R) rethrows -> R { try bytes.withUnsafeBytes(f) }
}
public struct Locale: Hashable, Sendable {
    public var identifier: String
    public init(identifier: String) { self.identifier = identifier }
    /// From the C locale variables; `en_US` where none says.
    public static let current: Locale = {
        for name in ["LC_ALL", "LC_MESSAGES", "LANG"] {
            guard let v = getenv(name) else { continue }
            let id = String(String(cString: v).prefix { $0 != "." && $0 != "@" })
            if !id.isEmpty && id != "C" && id != "POSIX" { return Locale(identifier: id) }
        }
        return Locale(identifier: "en_US")
    }()

    // Foundation's parts, so that the same code reads them with either Locale.
    public struct LanguageCode: Hashable, Sendable { public let identifier: String }
    public struct Script: Hashable, Sendable { public let identifier: String }
    public struct Region: Hashable, Sendable { public let identifier: String }
    public struct Language: Hashable, Sendable { public let languageCode: LanguageCode?, script: Script?, region: Region? }
    public var language: Language {
        let parts = identifier.prefix { $0 != "@" && $0 != "." }.split { $0 == "-" || $0 == "_" }.map(String.init)
        // A script has four letters, a region two letters or three digits.
        let script = parts.dropFirst().first { $0.count == 4 }
        let region = parts.dropFirst().first { $0.count == 2 || $0.count == 3 && $0.allSatisfy(\.isNumber) }
        return Language(languageCode: parts.first.map(LanguageCode.init), script: script.map(Script.init), region: region.map(Region.init))
    }
    public var region: Region? { language.region }
}
#endif
#if os(WASI)
private let environ: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>? = nil      // a page has no environment
#endif
public final class ProcessInfo { public static let processInfo = ProcessInfo(); public var systemUptime: Double { let t = monotonicClock(); return Double(t.tv_sec) + Double(t.tv_nsec) / 1e9 }; public var environment: [String: String] { let all: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>? = environ; var out: [String: String] = [:], i = 0; while let entry = all?[i] { let line = String(cString: entry); i += 1; if let eq = line.firstIndex(of: "=") { out[String(line[..<eq])] = String(line[line.index(after: eq)...]) } }; return out }; public var arguments: [String] { CommandLine.arguments } }
public typealias TimeInterval = Double
public extension NSString {
    func replacingCharacters(in r: NSRange, with s: String) -> String {
        var v = u; v.replaceSubrange(r.location..<(r.location + r.length), with: Array(s.utf16)); return String(decoding: v, as: UTF16.self)
    }
}
// Names the shared text options map to on iOS; unused here.
public enum UIReturnKeyType { case `default`, go, search, send, next, done }
public enum UIKeyboardType { case `default`, asciiCapable, numberPad, phonePad, URL, emailAddress, decimalPad, numbersAndPunctuation }
public enum UITextAutocapitalizationType { case none, words, sentences, allCharacters }
public struct UITextContentType: Hashable, Sendable { public var rawValue: String; public init(rawValue: String) { self.rawValue = rawValue } }
#endif
