/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */

// A small binary form for Codable values, without Foundation. Saved state and the platform bridge use it, and
// Kotlin reads and writes the same bytes (BinaryValue.kt in the Android host).
//
// One tag byte, then: 0 null; 1 bool (1 byte); 2 whole number (8 bytes); 3 decimal number (8 bytes);
// 4 text (length, UTF-8); 5 bytes (length, bytes); 6 list (count, values); 7 map (count, then for each
// entry the key's length and UTF-8 and a value). Lengths and counts are 4 bytes. Little-endian throughout.

/// One value of the binary form.
public indirect enum BinaryValue: Equatable, Sendable {
    case null
    case bool(Bool)
    case int(Int64)
    case double(Double)
    case string(String)
    case bytes([UInt8])
    case list([BinaryValue])
    case map([String: BinaryValue])

    public func encoded() -> [UInt8] {
        var out: [UInt8] = []
        write(into: &out)
        return out
    }

    fileprivate var depth: Int {
        switch self {
        case .list(let l): var d = 0; for v in l { d = max(d, v.depth) }; return d + 1
        case .map(let m): var d = 0; for v in m.values { d = max(d, v.depth) }; return d + 1
        default: return 1
        }
    }

    private func write(into out: inout [UInt8]) {
        func number(_ n: UInt64, _ count: Int) { for i in 0..<count { out.append(UInt8(truncatingIfNeeded: n >> (8 * UInt64(i)))) } }
        func text(_ s: String) { let u = Array(s.utf8); number(UInt64(u.count), 4); out += u }
        switch self {
        case .null: out.append(0)
        case .bool(let b): out.append(1); out.append(b ? 1 : 0)
        case .int(let i): out.append(2); number(UInt64(bitPattern: i), 8)
        case .double(let d): out.append(3); number(d.bitPattern, 8)
        case .string(let s): out.append(4); text(s)
        case .bytes(let b): out.append(5); number(UInt64(b.count), 4); out += b
        case .list(let l): out.append(6); number(UInt64(l.count), 4); for v in l { v.write(into: &out) }
        case .map(let m):
            out.append(7); number(UInt64(m.count), 4)
            for key in m.keys.sorted() { text(key); m[key]!.write(into: &out) }     // the same bytes every time
        }
    }

    /// Nil when the bytes are damaged, cut short or followed by more.
    public static func decode(_ bytes: [UInt8]) -> BinaryValue? {
        var i = 0
        let value = read(bytes, &i, 0)
        return i == bytes.count ? value : nil
    }

    private static func read(_ b: [UInt8], _ i: inout Int, _ depth: Int) -> BinaryValue? {
        func number(_ count: Int) -> UInt64? {
            guard count <= b.count - i else { return nil }
            var n: UInt64 = 0
            for k in 0..<count { n |= UInt64(b[i + k]) << (8 * UInt64(k)) }
            i += count
            return n
        }
        func take() -> ArraySlice<UInt8>? {
            guard let n = number(4), n <= UInt64(b.count - i) else { return nil }
            defer { i += Int(n) }
            return b[i..<(i + Int(n))]
        }
        guard depth < 512, let tag = number(1) else { return nil }
        switch tag {
        case 0: return .null
        case 1: return number(1).map { .bool($0 != 0) }
        case 2: return number(8).map { .int(Int64(bitPattern: $0)) }
        case 3: return number(8).map { .double(Double(bitPattern: $0)) }
        case 4: return take().map { .string(String(decoding: $0, as: UTF8.self)) }
        case 5: return take().map { .bytes(Array($0)) }
        case 6:
            guard let n = number(4), n <= UInt64(b.count - i) else { return nil }
            var list: [BinaryValue] = []
            for _ in 0..<n { guard let v = read(b, &i, depth + 1) else { return nil }; list.append(v) }
            return .list(list)
        case 7:
            guard let n = number(4), n <= UInt64(b.count - i) else { return nil }
            var map: [String: BinaryValue] = [:]
            for _ in 0..<n {
                guard let k = take(), let v = read(b, &i, depth + 1) else { return nil }
                map[String(decoding: k, as: UTF8.self)] = v
            }
            return .map(map)
        default: return nil
        }
    }
}

/// Codable values to and from the binary form.
public enum BinaryCoder {
    public static func value<T: Encodable>(of value: T) throws -> BinaryValue {
        let box = BinaryBox()
        try BinaryEncoding(box: box, codingPath: []).put(value)
        return box.value
    }
    public static func encode<T: Encodable>(_ value: T) throws -> [UInt8] {
        let v = try self.value(of: value)
        // What `decode` would refuse fails here, where the caller can tell.
        guard v.depth <= 512 else { throw EncodingError.invalidValue(value, .init(codingPath: [], debugDescription: "Nested deeper than 512")) }
        return v.encoded()
    }
    public static func decode<T: Decodable>(_ type: T.Type, from value: BinaryValue) throws -> T {
        try BinaryDecoding(value: value, codingPath: []).take(type)
    }
    public static func decode<T: Decodable>(_ type: T.Type, from bytes: [UInt8]) throws -> T {
        guard let value = BinaryValue.decode(bytes) else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Not a binary value"))
        }
        return try decode(type, from: value)
    }
}

// MARK: - Encoding

/// Where one value is put together; containers fill it after they are handed out.
private final class BinaryBox {
    enum Content { case value(BinaryValue), list([BinaryBox]), map([String: BinaryBox]) }
    var content = Content.value(.null)
    var value: BinaryValue {
        switch content {
        case .value(let v): return v
        case .list(let l): return .list(l.map(\.value))
        case .map(let m): return .map(m.mapValues(\.value))
        }
    }
    func add(_ child: BinaryBox) {
        if case .list(var l) = content { content = .value(.null); l.append(child); content = .list(l) }
    }
    func set(_ key: String, _ child: BinaryBox) {
        if case .map(var m) = content { content = .value(.null); m[key] = child; content = .map(m) }
    }
}

private struct AnyCodingKey: CodingKey {
    var stringValue: String, intValue: Int?
    init(_ s: String) { stringValue = s }
    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { self.intValue = intValue; stringValue = String(intValue) }
}

private struct BinaryEncoding: Encoder {
    let box: BinaryBox
    let codingPath: [CodingKey]
    var userInfo: [CodingUserInfoKey: Any] { [:] }

    func put<T: Encodable>(_ value: T) throws {
        if let bytes = value as? [UInt8] { box.content = .value(.bytes(bytes)) } else { try value.encode(to: self) }
    }
    func container<Key: CodingKey>(keyedBy type: Key.Type) -> KeyedEncodingContainer<Key> {
        if case .map = box.content {} else { box.content = .map([:]) }
        return KeyedEncodingContainer(Keyed<Key>(box: box, codingPath: codingPath))
    }
    func unkeyedContainer() -> UnkeyedEncodingContainer {
        if case .list = box.content {} else { box.content = .list([]) }
        return Unkeyed(box: box, codingPath: codingPath)
    }
    func singleValueContainer() -> SingleValueEncodingContainer { Single(box: box, codingPath: codingPath) }

    private static func integer<T: FixedWidthInteger>(_ v: T) -> BinaryValue { .int(Int64(truncatingIfNeeded: v)) }

    struct Single: SingleValueEncodingContainer {
        let box: BinaryBox
        let codingPath: [CodingKey]
        private func set(_ v: BinaryValue) { box.content = .value(v) }
        mutating func encodeNil() throws { set(.null) }
        mutating func encode(_ v: Bool) throws { set(.bool(v)) }
        mutating func encode(_ v: String) throws { set(.string(v)) }
        mutating func encode(_ v: Double) throws { set(.double(v)) }
        mutating func encode(_ v: Float) throws { set(.double(Double(v))) }
        mutating func encode(_ v: Int) throws { set(integer(v)) }
        mutating func encode(_ v: Int8) throws { set(integer(v)) }
        mutating func encode(_ v: Int16) throws { set(integer(v)) }
        mutating func encode(_ v: Int32) throws { set(integer(v)) }
        mutating func encode(_ v: Int64) throws { set(integer(v)) }
        mutating func encode(_ v: UInt) throws { set(integer(v)) }
        mutating func encode(_ v: UInt8) throws { set(integer(v)) }
        mutating func encode(_ v: UInt16) throws { set(integer(v)) }
        mutating func encode(_ v: UInt32) throws { set(integer(v)) }
        mutating func encode(_ v: UInt64) throws { set(integer(v)) }
        mutating func encode<T: Encodable>(_ v: T) throws { try BinaryEncoding(box: box, codingPath: codingPath).put(v) }
    }

    struct Keyed<Key: CodingKey>: KeyedEncodingContainerProtocol {
        let box: BinaryBox
        let codingPath: [CodingKey]
        private func child(_ key: CodingKey) -> BinaryBox { let b = BinaryBox(); box.set(key.stringValue, b); return b }
        private func set(_ key: CodingKey, _ v: BinaryValue) { child(key).content = .value(v) }
        mutating func encodeNil(forKey k: Key) throws { set(k, .null) }
        mutating func encode(_ v: Bool, forKey k: Key) throws { set(k, .bool(v)) }
        mutating func encode(_ v: String, forKey k: Key) throws { set(k, .string(v)) }
        mutating func encode(_ v: Double, forKey k: Key) throws { set(k, .double(v)) }
        mutating func encode(_ v: Float, forKey k: Key) throws { set(k, .double(Double(v))) }
        mutating func encode(_ v: Int, forKey k: Key) throws { set(k, integer(v)) }
        mutating func encode(_ v: Int8, forKey k: Key) throws { set(k, integer(v)) }
        mutating func encode(_ v: Int16, forKey k: Key) throws { set(k, integer(v)) }
        mutating func encode(_ v: Int32, forKey k: Key) throws { set(k, integer(v)) }
        mutating func encode(_ v: Int64, forKey k: Key) throws { set(k, integer(v)) }
        mutating func encode(_ v: UInt, forKey k: Key) throws { set(k, integer(v)) }
        mutating func encode(_ v: UInt8, forKey k: Key) throws { set(k, integer(v)) }
        mutating func encode(_ v: UInt16, forKey k: Key) throws { set(k, integer(v)) }
        mutating func encode(_ v: UInt32, forKey k: Key) throws { set(k, integer(v)) }
        mutating func encode(_ v: UInt64, forKey k: Key) throws { set(k, integer(v)) }
        mutating func encode<T: Encodable>(_ v: T, forKey k: Key) throws {
            try BinaryEncoding(box: child(k), codingPath: codingPath + [k]).put(v)
        }
        mutating func nestedContainer<N: CodingKey>(keyedBy type: N.Type, forKey k: Key) -> KeyedEncodingContainer<N> {
            BinaryEncoding(box: child(k), codingPath: codingPath + [k]).container(keyedBy: type)
        }
        mutating func nestedUnkeyedContainer(forKey k: Key) -> UnkeyedEncodingContainer {
            BinaryEncoding(box: child(k), codingPath: codingPath + [k]).unkeyedContainer()
        }
        mutating func superEncoder() -> Encoder { BinaryEncoding(box: child(AnyCodingKey("super")), codingPath: codingPath) }
        mutating func superEncoder(forKey k: Key) -> Encoder { BinaryEncoding(box: child(k), codingPath: codingPath + [k]) }
    }

    struct Unkeyed: UnkeyedEncodingContainer {
        let box: BinaryBox
        let codingPath: [CodingKey]
        var count: Int { if case .list(let l) = box.content { return l.count }; return 0 }
        private func next() -> BinaryBox { let b = BinaryBox(); box.add(b); return b }
        private func add(_ v: BinaryValue) { next().content = .value(v) }
        mutating func encodeNil() throws { add(.null) }
        mutating func encode(_ v: Bool) throws { add(.bool(v)) }
        mutating func encode(_ v: String) throws { add(.string(v)) }
        mutating func encode(_ v: Double) throws { add(.double(v)) }
        mutating func encode(_ v: Float) throws { add(.double(Double(v))) }
        mutating func encode(_ v: Int) throws { add(integer(v)) }
        mutating func encode(_ v: Int8) throws { add(integer(v)) }
        mutating func encode(_ v: Int16) throws { add(integer(v)) }
        mutating func encode(_ v: Int32) throws { add(integer(v)) }
        mutating func encode(_ v: Int64) throws { add(integer(v)) }
        mutating func encode(_ v: UInt) throws { add(integer(v)) }
        mutating func encode(_ v: UInt8) throws { add(integer(v)) }
        mutating func encode(_ v: UInt16) throws { add(integer(v)) }
        mutating func encode(_ v: UInt32) throws { add(integer(v)) }
        mutating func encode(_ v: UInt64) throws { add(integer(v)) }
        mutating func encode<T: Encodable>(_ v: T) throws { try BinaryEncoding(box: next(), codingPath: codingPath).put(v) }
        mutating func nestedContainer<N: CodingKey>(keyedBy type: N.Type) -> KeyedEncodingContainer<N> {
            BinaryEncoding(box: next(), codingPath: codingPath).container(keyedBy: type)
        }
        mutating func nestedUnkeyedContainer() -> UnkeyedEncodingContainer { BinaryEncoding(box: next(), codingPath: codingPath).unkeyedContainer() }
        mutating func superEncoder() -> Encoder { BinaryEncoding(box: next(), codingPath: codingPath) }
    }
}

private func integer<T: FixedWidthInteger>(_ v: T) -> BinaryValue { .int(Int64(truncatingIfNeeded: v)) }

// MARK: - Decoding

private func mismatch(_ type: Any.Type, _ path: [CodingKey]) -> DecodingError {
    .typeMismatch(type, .init(codingPath: path, debugDescription: "The value is not a \(type)"))
}

private struct BinaryDecoding: Decoder {
    let value: BinaryValue
    let codingPath: [CodingKey]
    var userInfo: [CodingUserInfoKey: Any] { [:] }

    func take<T: Decodable>(_ type: T.Type) throws -> T {
        if type == [UInt8].self, case .bytes(let b) = value { return b as! T }
        return try T(from: self)
    }
    func container<Key: CodingKey>(keyedBy type: Key.Type) throws -> KeyedDecodingContainer<Key> {
        guard case .map(let m) = value else { throw mismatch([String: BinaryValue].self, codingPath) }
        return KeyedDecodingContainer(Keyed<Key>(map: m, codingPath: codingPath))
    }
    func unkeyedContainer() throws -> UnkeyedDecodingContainer {
        switch value {
        case .list(let l): return Unkeyed(list: l, codingPath: codingPath)
        case .bytes(let b): return Unkeyed(list: b.map { .int(Int64($0)) }, codingPath: codingPath)
        default: throw mismatch([BinaryValue].self, codingPath)
        }
    }
    func singleValueContainer() throws -> SingleValueDecodingContainer { Single(value: value, codingPath: codingPath) }

    struct Single: SingleValueDecodingContainer {
        let value: BinaryValue
        let codingPath: [CodingKey]
        func decodeNil() -> Bool { value == .null }
        private func integer<T: FixedWidthInteger>(_ type: T.Type) throws -> T {
            if case .int(let i) = value {
                if T.bitWidth == 64 { return T(truncatingIfNeeded: i) }
                if let v = T(exactly: i) { return v }
            }
            throw mismatch(T.self, codingPath)
        }
        private func decimal() throws -> Double {
            if case .double(let d) = value { return d }
            if case .int(let i) = value { return Double(i) }
            throw mismatch(Double.self, codingPath)
        }
        func decode(_ type: Bool.Type) throws -> Bool { if case .bool(let b) = value { return b }; throw mismatch(type, codingPath) }
        func decode(_ type: String.Type) throws -> String { if case .string(let s) = value { return s }; throw mismatch(type, codingPath) }
        func decode(_ type: Double.Type) throws -> Double { try decimal() }
        func decode(_ type: Float.Type) throws -> Float { Float(try decimal()) }
        func decode(_ type: Int.Type) throws -> Int { try integer(type) }
        func decode(_ type: Int8.Type) throws -> Int8 { try integer(type) }
        func decode(_ type: Int16.Type) throws -> Int16 { try integer(type) }
        func decode(_ type: Int32.Type) throws -> Int32 { try integer(type) }
        func decode(_ type: Int64.Type) throws -> Int64 { try integer(type) }
        func decode(_ type: UInt.Type) throws -> UInt { try integer(type) }
        func decode(_ type: UInt8.Type) throws -> UInt8 { try integer(type) }
        func decode(_ type: UInt16.Type) throws -> UInt16 { try integer(type) }
        func decode(_ type: UInt32.Type) throws -> UInt32 { try integer(type) }
        func decode(_ type: UInt64.Type) throws -> UInt64 { try integer(type) }
        func decode<T: Decodable>(_ type: T.Type) throws -> T { try BinaryDecoding(value: value, codingPath: codingPath).take(type) }
    }

    struct Keyed<Key: CodingKey>: KeyedDecodingContainerProtocol {
        let map: [String: BinaryValue]
        let codingPath: [CodingKey]
        var allKeys: [Key] { map.keys.compactMap { Key(stringValue: $0) } }
        func contains(_ key: Key) -> Bool { map[key.stringValue] != nil }
        private func entry(_ key: Key) throws -> BinaryValue {
            guard let v = map[key.stringValue] else {
                throw DecodingError.keyNotFound(key, .init(codingPath: codingPath, debugDescription: "No value for \(key.stringValue)"))
            }
            return v
        }
        private func single(_ key: Key) throws -> Single { Single(value: try entry(key), codingPath: codingPath + [key]) }
        func decodeNil(forKey k: Key) throws -> Bool { try entry(k) == .null }
        func decode(_ type: Bool.Type, forKey k: Key) throws -> Bool { try single(k).decode(type) }
        func decode(_ type: String.Type, forKey k: Key) throws -> String { try single(k).decode(type) }
        func decode(_ type: Double.Type, forKey k: Key) throws -> Double { try single(k).decode(type) }
        func decode(_ type: Float.Type, forKey k: Key) throws -> Float { try single(k).decode(type) }
        func decode(_ type: Int.Type, forKey k: Key) throws -> Int { try single(k).decode(type) }
        func decode(_ type: Int8.Type, forKey k: Key) throws -> Int8 { try single(k).decode(type) }
        func decode(_ type: Int16.Type, forKey k: Key) throws -> Int16 { try single(k).decode(type) }
        func decode(_ type: Int32.Type, forKey k: Key) throws -> Int32 { try single(k).decode(type) }
        func decode(_ type: Int64.Type, forKey k: Key) throws -> Int64 { try single(k).decode(type) }
        func decode(_ type: UInt.Type, forKey k: Key) throws -> UInt { try single(k).decode(type) }
        func decode(_ type: UInt8.Type, forKey k: Key) throws -> UInt8 { try single(k).decode(type) }
        func decode(_ type: UInt16.Type, forKey k: Key) throws -> UInt16 { try single(k).decode(type) }
        func decode(_ type: UInt32.Type, forKey k: Key) throws -> UInt32 { try single(k).decode(type) }
        func decode(_ type: UInt64.Type, forKey k: Key) throws -> UInt64 { try single(k).decode(type) }
        func decode<T: Decodable>(_ type: T.Type, forKey k: Key) throws -> T { try single(k).decode(type) }
        private func decoding(_ k: Key) throws -> BinaryDecoding { BinaryDecoding(value: try entry(k), codingPath: codingPath + [k]) }
        func nestedContainer<N: CodingKey>(keyedBy type: N.Type, forKey k: Key) throws -> KeyedDecodingContainer<N> { try decoding(k).container(keyedBy: type) }
        func nestedUnkeyedContainer(forKey k: Key) throws -> UnkeyedDecodingContainer { try decoding(k).unkeyedContainer() }
        func superDecoder() throws -> Decoder { BinaryDecoding(value: map["super"] ?? .null, codingPath: codingPath) }
        func superDecoder(forKey k: Key) throws -> Decoder { try decoding(k) }
    }

    struct Unkeyed: UnkeyedDecodingContainer {
        let list: [BinaryValue]
        let codingPath: [CodingKey]
        var currentIndex = 0
        var count: Int? { list.count }
        var isAtEnd: Bool { currentIndex >= list.count }
        private func peek() throws -> BinaryValue {
            guard !isAtEnd else { throw DecodingError.valueNotFound(BinaryValue.self, .init(codingPath: codingPath, debugDescription: "The list has ended")) }
            return list[currentIndex]
        }
        // The place only moves on when reading worked.
        private func single() throws -> Single { Single(value: try peek(), codingPath: codingPath) }
        private func decoding() throws -> BinaryDecoding { BinaryDecoding(value: try peek(), codingPath: codingPath) }
        private mutating func moved<T>(_ result: T) -> T { currentIndex += 1; return result }
        mutating func decodeNil() throws -> Bool {
            if try peek() == .null { currentIndex += 1; return true }
            return false
        }
        mutating func decode(_ type: Bool.Type) throws -> Bool { let v = try single().decode(type); return moved(v) }
        mutating func decode(_ type: String.Type) throws -> String { let v = try single().decode(type); return moved(v) }
        mutating func decode(_ type: Double.Type) throws -> Double { let v = try single().decode(type); return moved(v) }
        mutating func decode(_ type: Float.Type) throws -> Float { let v = try single().decode(type); return moved(v) }
        mutating func decode(_ type: Int.Type) throws -> Int { let v = try single().decode(type); return moved(v) }
        mutating func decode(_ type: Int8.Type) throws -> Int8 { let v = try single().decode(type); return moved(v) }
        mutating func decode(_ type: Int16.Type) throws -> Int16 { let v = try single().decode(type); return moved(v) }
        mutating func decode(_ type: Int32.Type) throws -> Int32 { let v = try single().decode(type); return moved(v) }
        mutating func decode(_ type: Int64.Type) throws -> Int64 { let v = try single().decode(type); return moved(v) }
        mutating func decode(_ type: UInt.Type) throws -> UInt { let v = try single().decode(type); return moved(v) }
        mutating func decode(_ type: UInt8.Type) throws -> UInt8 { let v = try single().decode(type); return moved(v) }
        mutating func decode(_ type: UInt16.Type) throws -> UInt16 { let v = try single().decode(type); return moved(v) }
        mutating func decode(_ type: UInt32.Type) throws -> UInt32 { let v = try single().decode(type); return moved(v) }
        mutating func decode(_ type: UInt64.Type) throws -> UInt64 { let v = try single().decode(type); return moved(v) }
        mutating func decode<T: Decodable>(_ type: T.Type) throws -> T { let v = try single().decode(type); return moved(v) }
        mutating func nestedContainer<N: CodingKey>(keyedBy type: N.Type) throws -> KeyedDecodingContainer<N> {
            let v = try decoding().container(keyedBy: type); return moved(v)
        }
        mutating func nestedUnkeyedContainer() throws -> UnkeyedDecodingContainer { let v = try decoding().unkeyedContainer(); return moved(v) }
        mutating func superDecoder() throws -> Decoder { let v = try decoding(); return moved(v) }
    }
}
