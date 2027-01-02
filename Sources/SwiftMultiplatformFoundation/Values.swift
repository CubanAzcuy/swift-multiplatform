/*
 * Copyright 2026 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: the URL, date, percent and base64 parts of Foundation that a library needs, in plain Swift.
#if os(Android) || os(Linux) || os(WASI)
#if COMPOSE_FOUNDATION
// The app has Foundation, so its values are ours too: a `Data` the app holds is the one a library takes.
@_exported import struct Foundation.Data
@_exported import struct Foundation.Date
@_exported import struct Foundation.Locale
@_exported import struct Foundation.URL
@_exported import struct Foundation.UUID
#else
#if os(Android)   // Android only
import Android
#elseif os(WASI)
import WASILibc
#else
import Glibc
#endif

/// An address, kept as written (characters an address may not have are percent encoded, as Foundation does).
public struct URL: Hashable, Sendable, CustomStringConvertible {
    public let absoluteString: String

    public init?(string: String) {
        if string.isEmpty { return nil }
        absoluteString = URL.encode(string, keeping: URL.addressBytes)
    }
    public init(fileURLWithPath p: String, isDirectory: Bool = false) {
        var p = p
        if isDirectory && !p.hasSuffix("/") { p += "/" }
        absoluteString = "file://" + URL.encode(p, keeping: URL.pathBytes)
    }
    private init(whole: String) { absoluteString = whole }
    public var description: String { absoluteString }

    public var scheme: String? {
        guard let colon = absoluteString.firstIndex(of: ":"), let first = absoluteString.first, first.isASCII, first.isLetter else { return nil }
        let s = absoluteString[..<colon]
        return s.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "+" || $0 == "-" || $0 == ".") } ? String(s) : nil
    }
    public var isFileURL: Bool { scheme?.lowercased() == "file" }

    /// Where the authority and the path are in `absoluteString`.
    private var parts: (authority: Substring?, path: Substring, rest: Substring) {
        var s = Substring(absoluteString)
        if let scheme { s = s.dropFirst(scheme.utf8.count + 1) }
        let end = s.firstIndex { $0 == "?" || $0 == "#" } ?? s.endIndex
        let rest = s[end...]
        s = s[..<end]
        guard s.hasPrefix("//") else { return (nil, s, rest) }
        s = s.dropFirst(2)
        let slash = s.firstIndex(of: "/") ?? s.endIndex
        return (s[..<slash], s[slash...], rest)
    }
    public var host: String? {
        guard var a = parts.authority else { return nil }
        if let at = a.lastIndex(of: "@") { a = a[a.index(after: at)...] }
        if a.hasPrefix("[") { return a.firstIndex(of: "]").map { String(a[a.index(after: a.startIndex)..<$0]) } }
        let h = a.prefix { $0 != ":" }
        return h.isEmpty ? nil : String(h)
    }
    /// Percent decoded, without a slash at the end.
    public var path: String {
        var p = parts.path
        while p.count > 1 && p.hasSuffix("/") { p = p.dropLast() }
        return String(p).removingPercentEncoding ?? String(p)
    }
    public var hasDirectoryPath: Bool { parts.path.hasSuffix("/") }
    public var lastPathComponent: String {
        let p = path
        return p == "/" ? p : String(p.split(separator: "/").last ?? "")
    }
    public var pathExtension: String {
        let name = lastPathComponent
        guard let dot = name.lastIndex(of: "."), dot != name.startIndex else { return "" }
        return String(name[name.index(after: dot)...])
    }
    public func appendingPathComponent(_ component: String, isDirectory: Bool = false) -> URL {
        let (authority, path, rest) = parts
        var p = String(path)
        if !p.isEmpty && !p.hasSuffix("/") { p += "/" } else if p.isEmpty && authority != nil { p = "/" }
        p += URL.encode(String(component.drop { $0 == "/" }), keeping: URL.pathBytes)
        if isDirectory && !p.hasSuffix("/") { p += "/" }
        return URL(whole: (scheme.map { $0 + ":" } ?? "") + (authority.map { "//" + $0 } ?? "") + p + rest)
    }
    public func appendingPathExtension(_ pathExtension: String) -> URL {
        let (authority, path, rest) = parts
        var p = path
        while p.hasSuffix("/") { p = p.dropLast() }
        // By bytes: which String.contains a module sees depends on what else the app imports.
        guard !p.isEmpty, !pathExtension.isEmpty, !pathExtension.utf8.contains(47) else { return self }
        let end = p.count < path.count ? "/" : ""
        return URL(whole: (scheme.map { $0 + ":" } ?? "") + (authority.map { "//" + $0 } ?? "") + p + "." + URL.encode(pathExtension, keeping: URL.pathBytes) + end + rest)
    }
    public func deletingPathExtension() -> URL {
        let e = pathExtension
        guard !e.isEmpty else { return self }
        let (authority, path, rest) = parts
        var p = path
        while p.hasSuffix("/") { p = p.dropLast() }
        guard let dot = p.lastIndex(of: ".") else { return self }   // of the encoded path: the extension may be longer there
        return URL(whole: (scheme.map { $0 + ":" } ?? "") + (authority.map { "//" + $0 } ?? "") + p[..<dot] + rest)
    }

    private static let addressBytes: Set<UInt8> = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~:/?#[]@!$&'()*+,;=%".utf8)
    private static let pathBytes: Set<UInt8> = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~/@!$&'()*+,;=:".utf8)
    private static func encode(_ s: String, keeping: Set<UInt8>) -> String {
        if s.utf8.allSatisfy(keeping.contains) { return s }
        let digits = Array("0123456789ABCDEF".utf8)
        var out: [UInt8] = []
        for b in s.utf8 { if keeping.contains(b) { out.append(b) } else { out += [37, digits[Int(b >> 4)], digits[Int(b & 15)]] } }
        return String(decoding: out, as: UTF8.self)
    }
}

/// A moment, in seconds since 1970 (UTC).
public struct Date: Hashable, Comparable, Sendable {
    public var timeIntervalSince1970: Double
    public init() { let t = wallClock(); timeIntervalSince1970 = Double(t.tv_sec) + Double(t.tv_nsec) / 1e9 }
    public init(timeIntervalSince1970: Double) { self.timeIntervalSince1970 = timeIntervalSince1970 }
    public func timeIntervalSince(_ other: Date) -> Double { timeIntervalSince1970 - other.timeIntervalSince1970 }
    public func addingTimeInterval(_ seconds: Double) -> Date { Date(timeIntervalSince1970: timeIntervalSince1970 + seconds) }
    public static func < (a: Date, b: Date) -> Bool { a.timeIntervalSince1970 < b.timeIntervalSince1970 }
}

public extension String {
    /// nil when a `%` isn't followed by two hex digits or the bytes aren't UTF-8.
    @_disfavoredOverload var removingPercentEncoding: String? {
        if !utf8.contains(37) { return self }
        var out: [UInt8] = [], i = utf8.startIndex
        func hex(_ b: UInt8) -> UInt8? {
            switch b { case 48...57: return b - 48; case 65...70: return b - 55; case 97...102: return b - 87; default: return nil }
        }
        while i != utf8.endIndex {
            let b = utf8[i]; utf8.formIndex(after: &i)
            if b != 37 { out.append(b); continue }
            guard i != utf8.endIndex, let high = hex(utf8[i]) else { return nil }
            utf8.formIndex(after: &i)
            guard i != utf8.endIndex, let low = hex(utf8[i]) else { return nil }
            utf8.formIndex(after: &i)
            out.append(high << 4 | low)
        }
        return String(validating: out, as: UTF8.self)
    }
}

public extension Data {
    /// Standard base64 with its padding.
    @_disfavoredOverload func base64EncodedString() -> String {
        let t = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/".utf8)
        var out: [UInt8] = [], i = 0
        out.reserveCapacity((bytes.count + 2) / 3 * 4)
        while i < bytes.count {
            let n = Swift.min(3, bytes.count - i)
            var v: UInt32 = 0
            for k in 0..<3 { v = v << 8 | (k < n ? UInt32(bytes[i + k]) : 0) }
            for k in 0..<4 { out.append(k <= n ? t[Int(v >> UInt32(18 - 6 * k) & 63)] : 61) }
            i += 3
        }
        return String(decoding: out, as: UTF8.self)
    }
    /// Standard base64 with its padding; nil for anything else.
    @_disfavoredOverload init?(base64Encoded text: String) {
        var out: [UInt8] = [], bits: UInt32 = 0, count = 0, padding = 0, length = 0
        for c in text.utf8 {
            let v: UInt8
            switch c {
            case 65...90: v = c - 65
            case 97...122: v = c - 71
            case 48...57: v = c + 4
            case 43: v = 62
            case 47: v = 63
            case 61: padding += 1; length += 1; continue
            default: return nil
            }
            if padding > 0 { return nil }
            length += 1
            bits = bits << 6 | UInt32(v); count += 6
            if count >= 8 { count -= 8; out.append(UInt8(truncatingIfNeeded: bits >> UInt32(count))) }
        }
        guard length % 4 == 0, padding <= 2 else { return nil }
        self.init(out)
    }
}
#endif
#endif
