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
// Modified for SwiftMultiplatform: translated to Swift; what the holder has to know anew is only written when there is something.

/// Lets a saved value be written into the object `init` made, `MutableState` for one.
public protocol RestorableValue: AnyObject {
    var savedValue: Any { get }
    func restore(from saved: Any)
}

extension MutableState: RestorableValue {
    public var savedValue: Any { untrackedValue }
    public func restore(from saved: Any) { if let v = saved as? T { value = v } }
}

/// Compose's lists and sets are Parcelable on Android, so `rememberSaveable { mutableStateListOf() }` keeps their elements.
extension SnapshotStateList: RestorableValue {
    public var savedValue: Any { SnapshotEngine.withLock { current } }
    public func restore(from saved: Any) { if let elements = saved as? [Element] { replaceAll(elements) } }
}

extension SnapshotStateSet: RestorableValue {
    public var savedValue: Any { orderedElements }
    public func restore(from saved: Any) {
        if let elements = saved as? [Element] { removeAll(); addAll(elements) }
    }
}

/// `remember` for a value that is there again after its composition is gone: an item that scrolled away, a page under another one, or the
/// whole app started again. `rememberSaveable { mutableStateOf(false) }` works: what the state holds is saved. Made anew when an input changes.
public func rememberSaveable<T>(_ inputs: AnyHashable..., file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, init initial: () -> T) -> T {
    rememberSaveableImpl(inputs, file, line, column, save: nil, restore: { saved in
        .into { v in
            if let r = v as? RestorableValue { r.restore(from: saved); return v }
            return saved as? T ?? v
        }
    }, initial)
}

/// With a saver for the value itself: a state object, say.
public func rememberSaveable<T, S>(_ inputs: AnyHashable..., saver: Saver<T, S>, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, init initial: () -> T) -> T {
    rememberSaveableImpl(inputs, file, line, column, save: { value, scope in saver.save(value, in: scope) }, restore: { ($0 as? S).flatMap(saver.restore).map { .value($0) } }, initial)
}

/// With a saver for what a `MutableState` holds.
public func rememberSaveable<T, S>(_ inputs: AnyHashable..., stateSaver: Saver<T, S>, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                   init initial: () -> MutableState<T>) -> MutableState<T> {
    rememberSaveableImpl(inputs, file, line, column, save: { state, scope in stateSaver.save(state.untrackedValue, in: scope) }, restore: { saved in
        (saved as? S).flatMap(stateSaver.restore).map { v in .into { $0.value = v; return $0 } }   // the state `init` makes, for its policy
    }, initial)
}

/// What was saved: the value, or something to do to the one `init` makes.
enum RestoredValue<T> { case value(T), into((T) -> T) }

/// `save` nil: the value as it is.
func rememberSaveableImpl<T>(_ inputs: [AnyHashable], _ file: StaticString, _ line: UInt, _ column: UInt, save: ((T, SaverScope) -> Any?)?, restore: (Any) -> RestoredValue<T>?, _ initial: () -> T) -> T {
    guard let c = Composer.current else { preconditionFailure("rememberSaveable outside composition") }
    let registry = LocalSaveableStateRegistry.current, site = siteKey(file, line, column), key = c.currentCompositeKeyHash &* 31 &+ site
    let holder = c.rememberImpl(site, keys: [saveableRegistryKey(registry, c)]) { () -> SaveableHolder<T> in
        let value: T
        switch registry?.consumeRestored(key).flatMap(restore) {
        case .value(let v)?: value = v
        case .into(let f)?: value = f(initial())
        case nil: value = initial()
        }
        return SaveableHolder(save, registry, key, value, inputs)
    }
    // Another input: a new value, in the same place among those that share the key.
    let same = holder.inputs == inputs, value = same ? holder.value : initial()
    if !same || save != nil || holder.registry !== registry { c.recordSideEffect { holder.update(save, registry, value, inputs) } }
    return value
}

/// A list's item used for another one starts from what the other's registry kept. Movable content takes its values along.
private func saveableRegistryKey(_ registry: SaveableStateRegistry?, _ c: Composer) -> AnyHashable {
    if c.isInMovableContent { return AnyHashable(1) }
    return registry.map { AnyHashable(ObjectIdentifier($0)) } ?? AnyHashable(0)
}

private final class SaveableHolder<T>: RememberObserver {
    private var save: ((T, SaverScope) -> Any?)?
    private let key: Int
    private(set) weak var registry: SaveableStateRegistry?
    private(set) var value: T, inputs: [AnyHashable]
    private var token: Int?

    init(_ save: ((T, SaverScope) -> Any?)?, _ registry: SaveableStateRegistry?, _ key: Int, _ value: T, _ inputs: [AnyHashable]) {
        self.save = save; self.registry = registry; self.key = key; self.value = value; self.inputs = inputs
    }
    func update(_ save: ((T, SaverScope) -> Any?)?, _ registry: SaveableStateRegistry?, _ value: T, _ inputs: [AnyHashable]) {
        self.save = save; self.value = value; self.inputs = inputs
        if self.registry !== registry {
            let registered = token != nil || self.registry == nil
            onForgotten()
            self.registry = registry
            if registered { onRemembered() }
        }
    }
    private func saved() -> Any? {
        guard let save else { return (value as? RestorableValue)?.savedValue ?? value }
        return save(value, registry ?? PropertyListSaverScope() as SaverScope)
    }

    /// Compose's `requireCanBeSaved`: what is registered has to be something the registry keeps (`requireSaveable` says when it stops).
    private func requireCanBeSaved(_ registry: SaveableStateRegistry) -> Bool {
        guard let v = saved(), !registry.canBeSaved(v) else { return true }
        return SavedValue.serializableInCompose(v)
    }
    private func refusal() -> String {
        let v = saved() ?? value
        guard String(describing: type(of: value)).hasPrefix("MutableState<") else { return cannotBeSavedMessage(v) }
        return "MutableState containing \(v) cannot be saved using the current SaveableStateRegistry. The default implementation only "
            + "supports types which can be stored inside the Bundle. Please consider implementing a custom Saver for this class and "
            + "pass it as a stateSaver parameter to rememberSaveable()."
    }

    func onRemembered() {
        if let registry { requireSaveable(requireCanBeSaved(registry), refusal()) }
        token = registry?.registerToken(key) { [unowned self] in self.saved() }
    }
    func onForgotten() {
        if let token { registry?.unregisterToken(key, token) }
        token = nil
    }
}
