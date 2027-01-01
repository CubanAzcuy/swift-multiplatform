/*
 * Copyright 2020 The Android Open Source Project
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

// Modified for SwiftMultiplatform: the values become bytes instead of a Bundle, and Kotlin puts those in the view's saved state.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// `rememberSaveable`'s values as bytes for Android's `Bundle`.
enum SavedState {
    /// Leaves out what it can't write; the app then starts with that value as new.
    static func encode(_ d: [String: Any]) -> [UInt8] {
        let entries = d.compactMap { k, v in bytes(v).map { bytes(k)! + $0 } }
        return [8] + number(UInt64(entries.count)) + entries.joined()
    }
    static func decode(_ b: [UInt8]) -> [String: Any] {
        var i = 0
        return b.isEmpty ? [:] : take(b, &i) as? [String: Any] ?? [:]
    }
    private static func number(_ n: UInt64) -> [UInt8] { (0..<8).map { UInt8(truncatingIfNeeded: n >> (8 * UInt64($0))) } }
    private static func bytes(_ v: Any) -> [UInt8]? {
        // Before the arrays: bytes are kept as they are, not as an array of values.
        if type(of: v) == [UInt8].self || type(of: v) == [UInt8]?.self, let x = v as? [UInt8] { return [12] + number(UInt64(x.count)) + x }
        switch v {
        case let x as Bool: return [1, x ? 1 : 0]
        case let x as Int: return [2] + number(UInt64(bitPattern: Int64(x)))
        case let x as Double: return [3] + number(x.bitPattern)
        case let x as Float: return [4] + number(UInt64(x.bitPattern))
        case let x as CGFloat: return [5] + number(Double(x).bitPattern)
        case let x as Date: return [13] + number(x.timeIntervalSince1970.bitPattern)
        case let x as Data: return [14] + number(UInt64(x.count)) + [UInt8](x)
        #if os(Android)
        case let x as JavaObject:
            let u = Array((JavaObject.call("dev.swiftmultiplatform.Bridge", "parcelText", .object(x)).string ?? "").utf8)
            return u.isEmpty ? nil : [15] + number(UInt64(u.count)) + u
        #endif
        case let x as String: let u = Array(x.utf8); return [6] + number(UInt64(u.count)) + u
        case let x as Int64: return [9] + number(UInt64(bitPattern: x))
        case let x as Int32: return [10] + number(UInt64(bitPattern: Int64(x)))
        case let x as UInt: return [11] + number(UInt64(x))
        case let x as [String: Any]:
            var o = [8] + number(UInt64(x.count))
            for (k, e) in x { guard let e = bytes(e) else { return nil }; o += bytes(k)! + e }
            return o
        case let x as [Any]:
            var o = [7] + number(UInt64(x.count))
            for e in x { guard let e = bytes(e) else { return nil }; o += e }
            return o
        default: return nil
        }
    }
    /// Nil for anything damaged or unknown: the app then starts without it.
    private static func take(_ b: [UInt8], _ i: inout Int) -> Any? {
        func number() -> UInt64? {
            guard i + 8 <= b.count else { return nil }
            defer { i += 8 }
            return (0..<8).reduce(0) { $0 | UInt64(b[i + $1]) << (8 * UInt64($1)) }
        }
        func count() -> Int? { number().flatMap { $0 <= UInt64(b.count) ? Int($0) : nil } }
        guard i < b.count else { return nil }
        let kind = b[i]; i += 1
        switch kind {
        case 1: guard i < b.count else { return nil }; i += 1; return b[i - 1] != 0
        case 2: return number().map { Int(Int64(bitPattern: $0)) }
        case 3: return number().map { Double(bitPattern: $0) }
        case 4: return number().map { Float(bitPattern: UInt32(truncatingIfNeeded: $0)) }
        case 5: return number().map { CGFloat(Double(bitPattern: $0)) }
        case 6:
            guard let n = count(), i + n <= b.count else { return nil }
            defer { i += n }
            return String(decoding: b[i..<i + n], as: UTF8.self)
        case 7:
            guard let n = count() else { return nil }
            var a: [Any] = []
            for _ in 0..<n { guard let e = take(b, &i) else { return nil }; a.append(e) }
            return a
        case 8:
            guard let n = count() else { return nil }
            var d: [String: Any] = [:]
            for _ in 0..<n { guard let k = take(b, &i) as? String, let e = take(b, &i) else { return nil }; d[k] = e }
            return d
        case 9: return number().map { Int64(bitPattern: $0) }
        case 10: return number().map { Int32(truncatingIfNeeded: $0) }
        case 11: return number().map { UInt($0) }
        case 12:
            guard let n = count(), i + n <= b.count else { return nil }
            defer { i += n }
            return Array(b[i..<i + n])
        case 13: return number().map { Date(timeIntervalSince1970: Double(bitPattern: $0)) }
        case 14:
            guard let n = count(), i + n <= b.count else { return nil }
            defer { i += n }
            return Data(b[i..<i + n])
        #if os(Android)
        case 15:
            guard let n = count(), i + n <= b.count else { return nil }
            defer { i += n }
            return JavaObject.call("dev.swiftmultiplatform.Bridge", "parcelValue", .string(String(decoding: b[i..<i + n], as: UTF8.self))).object
        #endif
        default: return nil
        }
    }
}

#if os(Android)
extension JavaObject: PlatformSaveable {
    /// Only a `Parcelable` can be kept by `rememberSaveable`.
    public var isSaveable: Bool { JavaObject.call("dev.swiftmultiplatform.Bridge", "isParcelable", .object(self)).bool == true }
}

/// A saveable page's `SavedStateRegistryOwner`, for Android views in it (SaveableStateRegistryWrapper): its state is one more saved
/// value of the page.
func saveablePageOwner(_ registry: SaveableStateRegistry, content: () -> Void) {
    let page = remember(AnyHashable(ObjectIdentifier(registry))) { SaveablePageOwner(registry) }
    CompositionLocalProvider(LocalSavedStateRegistryOwner.provides(page.owner), content: content)
}
private final class SaveablePageOwner {
    /// No call site has this key.
    private static let key = Int.min + 0x5a5ed
    let owner: JavaObject?
    init(_ registry: SaveableStateRegistry) {
        let restored = registry.consumeRestored(Self.key) as? String ?? ""
        let owner = JavaObject.call("dev.swiftmultiplatform.Bridge", "saveablePageOwner", .string(restored)).object
        self.owner = owner
        _ = registry.register(Self.key) {
            let text = owner.map { JavaObject.call("dev.swiftmultiplatform.Bridge", "savePageOwner", .object($0)).string ?? "" }
            return text.flatMap { $0.isEmpty ? nil : $0 }
        }
    }
}
#endif
#endif
