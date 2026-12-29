/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; keys are numbers, the state is saved as a property list. What can't be saved stops the
// app as in Compose, on Apple's platforms in debug builds only: a release build leaves it out.
#if os(Android) || os(Linux) || os(WASI)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

/// Values that outlive their composition. Lists have one for each item, so `rememberSaveable` has its value again when an item scrolls
/// away and back; an app keeps `performSavePropertyList()` for when it is started again.
public final class SaveableStateRegistry: SaverScope {
    private let accepts: ((Any) -> Bool)?
    /// Whether `performSave` asks `canBeSaved` about each value: when whoever made the registry gave the answer.
    var asks: Bool
    private var restored: [Int: Any]
    /// Usually one provider a key: a small array, not a dictionary for each key.
    private var providers: [Int: [(token: Int, fn: () -> Any?)]] = [:]
    /// Goes on after `reset`, so an old token never removes a new provider.
    private var nextToken = 0
    private var uuidTokens: [UUID: Int] = [:]

    /// `canBeSaved` says what the place this is saved to can keep; without it, what a property list can.
    public init(restored: [Int: Any] = [:], canBeSaved: ((Any) -> Bool)? = nil) { self.restored = restored; accepts = canBeSaved; asks = canBeSaved != nil }

    public func canBeSaved(_ value: Any) -> Bool { accepts?(value) ?? SwiftMultiplatformRuntime.canBeSaved(value) }

    /// The same registry for other content (a list's item used again).
    public func reset(restored: [Int: Any]) {
        self.restored = restored
        providers.removeAll(keepingCapacity: true)
        uuidTokens.removeAll()
    }

    /// The next value kept for `key`. A key that several places share (one call in a loop) has them all, in the order they were registered.
    public func consumeRestored(_ key: Int) -> Any? {
        guard !restored.isEmpty, let value = restored.removeValue(forKey: key) else { return nil }
        guard var list = SaveableStateRegistry.values(value), let first = list.first else { return value }
        list.removeFirst()
        if !list.isEmpty { restored[key] = SaveableStateRegistry.stored(list) }
        return first is NothingSaved ? nil : first
    }

    /// Several values of one key: a dictionary, so that it stays a property list.
    private static let listKey = "SwiftMultiplatform.values"
    static func values(_ v: Any) -> [Any]? { (v as? [String: Any]).flatMap { $0.count == 1 ? $0[listKey] as? [Any] : nil } }
    static func stored(_ list: [Any]) -> Any { [listKey: list] }

    func registerToken(_ key: Int, provider: @escaping () -> Any?) -> Int {
        nextToken &+= 1
        providers[key, default: []].append((nextToken, provider))
        return nextToken
    }
    func unregisterToken(_ key: Int, _ token: Int) {
        guard var list = providers[key] else { return }
        list.removeAll { $0.token == token }
        providers[key] = list.isEmpty ? nil : list
    }

    /// `provider` returns nil when there is nothing to save.
    public func register(_ key: Int, provider: @escaping () -> Any?) -> UUID {
        let id = UUID()
        uuidTokens[id] = registerToken(key, provider: provider)
        return id
    }
    public func unregister(_ key: Int, _ id: UUID) {
        if let t = uuidTokens.removeValue(forKey: id) { unregisterToken(key, t) }
    }

    /// The values of now, and those kept that nobody asked for. One that this registry's own `canBeSaved` refuses is an error, as
    /// in Compose; a release build on Apple leaves it out.
    public func performSave() -> [Int: Any] {
        if providers.isEmpty { return restored }
        var out = restored
        for (key, entries) in providers {
            if entries.count == 1 { if let v = value(of: entries[0].fn) { out[key] = v } } else {
                out[key] = SaveableStateRegistry.stored(entries.map { value(of: $0.fn) ?? NothingSaved() })
            }
        }
        return out
    }

    private func value(of provider: () -> Any?) -> Any? {
        guard let v = provider() else { return nil }
        guard asks, !canBeSaved(v) else { return v }
        requireSaveable(SavedValue.serializableInCompose(v), cannotBeSavedMessage(v))
        return nil
    }
}

/// Where Compose stops for a value that can't be saved: always on Android and Linux, in debug builds on Apple.
func requireSaveable(_ ok: @autoclosure () -> Bool, _ message: @autoclosure () -> String, file: StaticString = #file, line: UInt = #line) {
    #if os(Android) || os(Linux) || os(WASI)
    precondition(ok(), message(), file: file, line: line)
    #else
    assert(ok(), message(), file: file, line: line)
    #endif
}

/// Compose's `generateCannotBeSavedErrorMessage`.
func cannotBeSavedMessage(_ value: Any) -> String {
    "\(value) cannot be saved using the current SaveableStateRegistry. The default implementation only supports types which can be "
        + "stored inside the Bundle. Please consider implementing a custom Saver for this class and pass it to rememberSaveable()."
}

/// Keeps the place of a value that saves nothing among others with the same key.
struct NothingSaved {}

public let LocalSaveableStateRegistry = staticCompositionLocalOf { nil as SaveableStateRegistry? }

/// Whether a property list can hold the value, which is what a screen's state is saved as on every platform. Nil can be saved.
public func canBeSaved(_ value: Any) -> Bool { SavedValue.propertyList(value) != nil }

#if os(Android)
/// A value of the platform's that saves itself: a `Parcelable` Java object.
public protocol PlatformSaveable { var isSaveable: Bool { get } }
#endif

/// Values as a property list and back: it has no nil, so that is written down.
enum SavedValue {
    private static let nilKey = "SwiftMultiplatform.nil", nothingKey = "SwiftMultiplatform.nothing"

    /// Nil if the value, or something in it, can't be saved.
    static func propertyList(_ value: Any) -> Any? {
        if value is NothingSaved { return [nothingKey: 1] }
        #if os(Android) || os(Linux) || os(WASI)
        if type(of: value) == [UInt8].self { return value }
        #endif
        switch value {
        case is String, is Int, is Double, is Float, is Bool, is Date, is Data, is Int64, is Int32, is UInt, is CGFloat:
            return unwrapped(value)
        default: break
        }
        guard let v = unwrapped(value) else { return [nilKey: 1] }
        #if os(Android)
        if let p = v as? PlatformSaveable { return p.isSaveable ? v : nil }
        #endif
        switch v {
        case let a as [Any]:
            var out: [Any] = []; out.reserveCapacity(a.count)
            for e in a { guard let e = propertyList(e) else { return nil }; out.append(e) }
            return out
        case let d as [String: Any]:
            var out: [String: Any] = [:]
            for (k, e) in d { guard let e = propertyList(e) else { return nil }; out[k] = e }
            return out
        default: return nil
        }
    }
    /// What a property list can't hold but Compose keeps (a `Serializable`): an enum, a set or a pair of such things, the other
    /// number types. Such a value is left out, not an error.
    static func serializableInCompose(_ value: Any) -> Bool {
        if propertyList(value) != nil { return true }
        guard let v = unwrapped(value) else { return true }
        if v is any BinaryInteger || v is any BinaryFloatingPoint || v is Character || v is UUID || v is URL { return true }
        #if !(os(Android) || os(Linux) || os(WASI))
        if v is Decimal { return true }
        #endif
        let mirror = Mirror(reflecting: v)
        switch mirror.displayStyle {
        case .enum: return true
        case .set, .collection, .tuple, .dictionary: return mirror.children.allSatisfy { serializableInCompose($0.value) }
        default: return false
        }
    }
    static func value(_ saved: Any) -> Any {
        if let d = saved as? [String: Any] {
            if d.count == 1 { if d[nilKey] != nil { return Optional<Any>.none as Any }; if d[nothingKey] != nil { return NothingSaved() } }
            return d.mapValues(value)
        }
        if saved is Data { return saved }
        #if os(Android) || os(Linux) || os(WASI)
        if type(of: saved) == [UInt8].self { return saved }
        #endif
        if let a = saved as? [Any] { return a.map(value) }
        return saved
    }
    private static func unwrapped(_ value: Any) -> Any? {
        let m = Mirror(reflecting: value)
        guard m.displayStyle == .optional else { return value }
        return m.children.first.flatMap { unwrapped($0.value) }
    }
}

extension SaveableStateRegistry {
    /// `performSave()` as a property list, for `NSUserActivity.userInfo` and the like. What can't be saved is left out.
    public func performSavePropertyList() -> [String: Any] {
        var out: [String: Any] = [:]
        for (k, v) in performSave() {
            // Of a shared key the others keep their places.
            if let list = SaveableStateRegistry.values(v) {
                out[String(k)] = SaveableStateRegistry.stored(list.map { SavedValue.propertyList($0) ?? SavedValue.propertyList(NothingSaved())! })
            } else if let v = SavedValue.propertyList(v) { out[String(k)] = v }
        }
        return out
    }

    public convenience init(propertyList: [String: Any]) { self.init(restored: SaveableStateRegistry.restored(propertyList)) }

    static func restored(_ propertyList: [String: Any]) -> [Int: Any] {
        var restored: [Int: Any] = [:]
        for (k, v) in propertyList { if let i = Int(k) { restored[i] = SavedValue.value(v) } }
        return restored
    }
}
