/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux) || os(WASI)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

// Codable saveable state: the same shape as SaveableStateRegistry / SaveableStateHolder, but
// values are stored as `Data` through a codec, so a whole registry can be persisted as one
// blob (scene state restoration, file-backed process death restore).

/// Turns any Codable value into bytes and back (Compose has no equivalent: it stores
/// property-list values; this is the portable Codable counterpart).
public protocol SaveableCodec: Sendable {
    func encode<T: Encodable>(_ value: T) throws -> Data
    func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T
}

#if os(Android) || os(Linux) || os(WASI)
/// Without Foundation there is no JSON coder: values are kept in the binary form (BinaryCoder).
public struct BinarySaveableCodec: SaveableCodec {
    public init() {}
    public func encode<T: Encodable>(_ value: T) throws -> Data { Data(try BinaryCoder.encode(value)) }
    public func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T { try BinaryCoder.decode(type, from: [UInt8](data)) }
}
public typealias DefaultSaveableCodec = BinarySaveableCodec
#else
/// JSON codec (Compose: n/a).
public struct JSONSaveableCodec: SaveableCodec {
    public init() {}

    public func encode<T: Encodable>(_ value: T) throws -> Data {
        try JSONEncoder().encode(value)
    }

    public func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        try JSONDecoder().decode(type, from: data)
    }
}
public typealias DefaultSaveableCodec = JSONSaveableCodec
#endif

/// Converts a value to a Codable form and back (the Codable counterpart of `Saver`).
public struct CodableSaver<Original, Saved: Codable> {
    public let save: (Original) -> Saved?
    public let restore: (Saved) -> Original?

    public init(save: @escaping (Original) -> Saved?, restore: @escaping (Saved) -> Original?) {
        self.save = save
        self.restore = restore
    }
}

/// Stores the value as-is (the Codable counterpart of `autoSaver`).
public func codableAutoSaver<T: Codable>() -> CodableSaver<T, T> {
    CodableSaver(save: { $0 }, restore: { $0 })
}

/// Saves a `MutableState`'s current value (the Codable counterpart of Compose's implicit
/// MutableState savers used with `rememberSaveable(stateSaver = ...)`).
public func mutableStateCodableSaver<T, Saved: Codable>(inner: CodableSaver<T, Saved>) -> CodableSaver<MutableState<T>, Saved> {
    CodableSaver(
        save: { inner.save($0.value) },
        restore: { saved in inner.restore(saved).map { mutableStateOf($0) } })
}

// MARK: - CodableSaveableStateRegistry

/// Lets a saved value be unregistered (Compose's `SaveableStateRegistry.Entry`).
public protocol SaveableRegistryEntry: AnyObject {
    func unregister()
}

final class CodableProviderBox {
    let fn: () -> Data?
    init(fn: @escaping () -> Data?) { self.fn = fn }
}

final class CodableProviderEntry: SaveableRegistryEntry {
    weak var registry: CodableSaveableStateRegistry?
    let key: String
    let box: CodableProviderBox
    private var unregistered = false

    init(registry: CodableSaveableStateRegistry, key: String, box: CodableProviderBox) {
        self.registry = registry
        self.key = key
        self.box = box
    }

    public func unregister() {
        guard !unregistered else { return }
        unregistered = true
        registry?.removeProvider(key: key, box: box)
        registry = nil
    }
}

/// A `SaveableStateRegistry` whose values are encoded `Data`, persistable as one blob
/// (the Codable counterpart of `SaveableStateRegistry`).
public final class CodableSaveableStateRegistry {
    /// Unconsumed restored values per key, oldest first (FIFO, like repeated providers).
    private var restored: [String: [Data]]
    private var providers: [String: [CodableProviderBox]] = [:]
    public let codec: any SaveableCodec
    /// Version written into every `performSaveBlob()` (Compose: n/a).
    public let schemaVersion: UInt32

    public init(restored: [String: [Data]] = [:], codec: any SaveableCodec = DefaultSaveableCodec(),
                schemaVersion: UInt32 = 1) {
        self.restored = restored
        self.codec = codec
        self.schemaVersion = schemaVersion
    }

    /// Takes the oldest restored value for `key` (nil if none).
    public func consumeRestored(key: String) -> Data? {
        guard var list = restored[key], !list.isEmpty else { return nil }
        let data = list.removeFirst()
        restored[key] = list.isEmpty ? nil : list
        return data
    }

    func removeProvider(key: String, box: CodableProviderBox) {
        guard var list = providers[key] else { return }
        list.removeAll { $0 === box }
        providers[key] = list.isEmpty ? nil : list
    }

    /// Registers a provider of encoded values for `key` (a duplicate key yields FIFO order).
    public func registerProvider(key: String, valueProvider: @escaping () -> Data?) -> any SaveableRegistryEntry {
        let box = CodableProviderBox(fn: valueProvider)
        providers[key, default: []].append(box)
        return CodableProviderEntry(registry: self, key: key, box: box)
    }

    /// Current values of every registered entry, plus restored values never consumed.
    public func performSave() -> [String: [Data]] {
        var out: [String: [Data]] = [:]
        for (key, list) in restored where !list.isEmpty { out[key] = list }
        for (key, boxes) in providers {
            let data = boxes.compactMap { $0.fn() }
            if !data.isEmpty { out[key] = data }   // in place of the restored list, as Compose
        }
        return out
    }

    /// `performSave()` as one blob: a 4-byte little-endian schema version prefix, then the
    /// codec-encoded value map.
    public func performSaveBlob(schemaVersion: UInt32? = nil) -> Data {
        var blob = Data()
        var version = (schemaVersion ?? self.schemaVersion).littleEndian
        withUnsafeBytes(of: &version) { blob.append(contentsOf: $0) }
        if let encoded = try? codec.encode(performSave()) { blob.append(encoded) }
        return blob
    }

    /// Restores a registry from `performSaveBlob()` output. Returns an empty registry when the
    /// blob is nil, truncated, of a different schema version, or corrupt.
    public static func restore(from blob: Data?, codec: any SaveableCodec = DefaultSaveableCodec(),
                               expectedSchemaVersion: UInt32 = 1) -> CodableSaveableStateRegistry {
        guard let blob, blob.count > 4 else { return CodableSaveableStateRegistry(codec: codec, schemaVersion: expectedSchemaVersion) }
        let version = UInt32(blob[blob.startIndex])
            | UInt32(blob[blob.startIndex + 1]) << 8
            | UInt32(blob[blob.startIndex + 2]) << 16
            | UInt32(blob[blob.startIndex + 3]) << 24
        guard version == expectedSchemaVersion else { return CodableSaveableStateRegistry(codec: codec, schemaVersion: expectedSchemaVersion) }
        guard let map = try? codec.decode([String: [Data]].self, from: blob.dropFirst(4)) else {
            return CodableSaveableStateRegistry(codec: codec, schemaVersion: expectedSchemaVersion)
        }
        return CodableSaveableStateRegistry(restored: map, codec: codec, schemaVersion: expectedSchemaVersion)
    }
}

/// The registry `rememberSaveableCodable` uses. Without one it saves to the registry `rememberSaveable` uses.
public let LocalCodableSaveableStateRegistry = staticCompositionLocalOf { nil as CodableSaveableStateRegistry? }

/// Deterministic FNV-1a 64-bit identity for a call site plus its composite key hash, so saved
/// state lines up across processes.
func codableSaveableKey(file: StaticString, line: UInt, column: UInt, composite: Int) -> String {
    var hash: UInt64 = 0xcbf29ce484222325
    for byte in "\(file):\(line):\(column)".utf8 {
        hash = (hash ^ UInt64(byte)) &* 0x100000001b3
    }
    hash = (hash ^ UInt64(bitPattern: Int64(composite))) &* 0x100000001b3
    return String(hash)
}

final class CodableSaveableEntry<T, Saved: Codable>: RememberObserver {
    let state: MutableState<T>
    let key: String
    let saver: CodableSaver<T, Saved>
    weak var registry: CodableSaveableStateRegistry?
    private var token: (any SaveableRegistryEntry)?

    init(state: MutableState<T>, key: String, saver: CodableSaver<T, Saved>,
         registry: CodableSaveableStateRegistry?) {
        self.state = state
        self.key = key
        self.saver = saver
        self.registry = registry
    }

    func onRemembered() {
        guard let registry else { return }
        let state = self.state, saver = self.saver, codec = registry.codec
        token = registry.registerProvider(key: key) {
            guard let saved = saver.save(state.untrackedValue) else { return nil }
            return try? codec.encode(saved)
        }
    }

    func onForgotten() {
        token?.unregister()
        token = nil
    }
}

/// `rememberSaveable` backed by a `CodableSaveableStateRegistry` (the Codable counterpart of
/// `rememberSaveable` with a Saver). Restores the saved value when the registry was created by
/// `restore(from:)`.
public func rememberSaveableCodable<T, Saved: Codable>(_ inputs: AnyHashable...,
                                                       saver: CodableSaver<T, Saved>,
                                                       key: String? = nil, file: StaticString = #fileID,
                                                       line: UInt = #line, column: UInt = #column,
                                                       init initialValue: () -> T) -> T {
    rememberCodableEntry(inputs, saver: saver, key: key, file: file, line: line, column: column,
                         initial: initialValue).state.value
}

/// `rememberSaveableCodable` returning a `MutableState` (Compose's
/// `rememberSaveable(stateSaver = ...)`; `stateSaver` is the value's saver).
public func rememberSaveableCodable<T, Saved: Codable>(_ inputs: AnyHashable...,
                                                       stateSaver: CodableSaver<T, Saved>,
                                                       key: String? = nil, file: StaticString = #fileID,
                                                       line: UInt = #line, column: UInt = #column,
                                                       init initialValue: () -> T) -> MutableState<T> {
    rememberCodableEntry(inputs, saver: stateSaver, key: key, file: file, line: line, column: column,
                         initial: initialValue).state
}

/// `rememberSaveableCodable` for directly-Codable values (Compose's `rememberSaveable { }`).
public func rememberSaveableCodable<T: Codable>(_ inputs: AnyHashable..., key: String? = nil,
                                                file: StaticString = #fileID, line: UInt = #line,
                                                column: UInt = #column, init initialValue: () -> T) -> T {
    rememberCodableEntry(inputs, saver: codableAutoSaver(), key: key, file: file, line: line,
                         column: column, initial: initialValue).state.value
}

private func rememberCodableEntry<T, Saved: Codable>(_ inputs: [AnyHashable],
                                                     saver: CodableSaver<T, Saved>, key: String?,
                                                     file: StaticString, line: UInt, column: UInt,
                                                     initial: () -> T) -> CodableSaveableEntry<T, Saved> {
    guard let c = Composer.current else { preconditionFailure("rememberSaveableCodable outside composition") }
    let site = siteKey(file, line, column)
    guard let registry = LocalCodableSaveableStateRegistry.current else {
        // Saved with everything else.
        let codec = DefaultSaveableCodec()
        return rememberSaveableImpl(inputs, file, line, column, save: { e, _ in saver.save(e.state.untrackedValue).flatMap { try? codec.encode([$0]) } }, restore: { saved in
            guard let d = saved as? Data, let v = (try? codec.decode([Saved].self, from: d))?.first.flatMap(saver.restore) else { return nil }
            return .value(CodableSaveableEntry(state: MutableState(v, policy: { areEqual($0, $1) }), key: "", saver: saver, registry: nil))
        }, { CodableSaveableEntry(state: MutableState(initial(), policy: { areEqual($0, $1) }), key: "", saver: saver, registry: nil) })
    }
    let saveKey = key ?? codableSaveableKey(file: file, line: line, column: column,
                                            composite: c.currentCompositeKeyHash &* 31 &+ site)
    let registryKey = AnyHashable(ObjectIdentifier(registry))
    return c.rememberImpl(site, keys: inputs + [registryKey]) { () -> CodableSaveableEntry<T, Saved> in
        let state = MutableState(initial(), policy: { areEqual($0, $1) })
        if let data = registry.consumeRestored(key: saveKey),
           let saved = try? registry.codec.decode(Saved.self, from: data), let restored = saver.restore(saved) {
            state.value = restored
        }
        return CodableSaveableEntry(state: state, key: saveKey, saver: saver, registry: registry)
    }
}

// MARK: - CodableSaveableStateHolder

/// Keeps saved state for content that leaves the composition, per key, as codec `Data`
/// (the Codable counterpart of `SaveableStateHolder`).
public final class CodableSaveableStateHolder {
    public private(set) var savedStates: [String: [String: [Data]]] = [:]
    public private(set) var activeRegistries: [String: CodableSaveableStateRegistry] = [:]
    public let codec: any SaveableCodec

    public init(codec: any SaveableCodec = DefaultSaveableCodec()) {
        self.codec = codec
    }

    func registry(for key: String) -> CodableSaveableStateRegistry {
        if let r = activeRegistries[key] { return r }
        let r = CodableSaveableStateRegistry(restored: savedStates.removeValue(forKey: key) ?? [:],
                                             codec: codec)
        activeRegistries[key] = r
        return r
    }

    /// Called when the keyed content leaves: snapshot its values for the next time it appears.
    func release(_ key: String) {
        guard let r = activeRegistries.removeValue(forKey: key) else { return }
        savedStates[key] = r.performSave()
    }

    /// Drops the saved state for `key` (Compose's `SaveableStateHolder.removeState`).
    public func removeState(key: String) {
        activeRegistries[key] = nil
        savedStates[key] = nil
    }

    /// Everything held, ready for `performSaveBlob`-style persistence.
    public func performSaveAll() -> [String: [String: [Data]]] {
        var out = savedStates
        for (key, r) in activeRegistries { out[key] = r.performSave() }
        return out
    }

    /// All held state as one versioned blob.
    public func performSaveBlob(schemaVersion: UInt32 = 1) -> Data {
        var blob = Data()
        var version = schemaVersion.littleEndian
        withUnsafeBytes(of: &version) { blob.append(contentsOf: $0) }
        if let encoded = try? codec.encode(performSaveAll()) { blob.append(encoded) }
        return blob
    }

    /// Restores a holder from `performSaveBlob()` output; an empty holder on nil/truncated/
    /// wrong-version/corrupt blobs.
    public static func restore(from blob: Data?, codec: any SaveableCodec = DefaultSaveableCodec(),
                               expectedSchemaVersion: UInt32 = 1) -> CodableSaveableStateHolder {
        let holder = CodableSaveableStateHolder(codec: codec)
        guard let blob, blob.count > 4 else { return holder }
        let version = UInt32(blob[blob.startIndex])
            | UInt32(blob[blob.startIndex + 1]) << 8
            | UInt32(blob[blob.startIndex + 2]) << 16
            | UInt32(blob[blob.startIndex + 3]) << 24
        guard version == expectedSchemaVersion else { return holder }
        guard let map = try? codec.decode([String: [String: [Data]]].self, from: blob.dropFirst(4)) else {
            return holder
        }
        holder.savedStates = map
        return holder
    }
}

final class CodableHolderEntryObserver: RememberObserver {
    let holder: CodableSaveableStateHolder
    let key: String
    init(_ holder: CodableSaveableStateHolder, _ key: String) {
        self.holder = holder
        self.key = key
    }
    func onRemembered() {}
    func onForgotten() { holder.release(key) }
}

public extension CodableSaveableStateHolder {
    /// Provides a per-key registry to `content`; codable state inside comes back when the same
    /// key reappears (Compose's `SaveableStateProvider`).
    func SaveableStateProvider(key: String, file: StaticString = #fileID, line: UInt = #line,
                               column: UInt = #column, content: () -> Void) {
        SwiftMultiplatformRuntime.key(key, file: file, line: line, column: column) {
            let c = composer()
            let site = siteKey(file, line, column)
            // Kept from the first run: after `removeState` the shown page stays as it is and is not saved when it leaves.
            let registry = c.rememberImpl(siteKey(file, line, column &+ 1), keys: [ObjectIdentifier(self)]) { self.registry(for: key) }
            CompositionLocalProvider(LocalCodableSaveableStateRegistry.provides(registry), content: content)
            // Remembered after the content so it is forgotten first (forgetting runs in reverse):
            // the content's values are still registered when we snapshot them.
            _ = c.rememberImpl(site, keys: []) { CodableHolderEntryObserver(self, key) }
        }
    }
}

/// `remember` a `CodableSaveableStateHolder` at this call site (Compose's
/// `rememberSaveableStateHolder`).
public func rememberCodableSaveableStateHolder(file: StaticString = #fileID, line: UInt = #line,
                                               column: UInt = #column) -> CodableSaveableStateHolder {
    remember(file: file, line: line, column: column) { CodableSaveableStateHolder() }
}
