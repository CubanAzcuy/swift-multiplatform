import SwiftMultiplatform
#if canImport(UIKit)
import UIKit

/// SwiftUI's `Binding<Value>`: a read/write reference to state owned elsewhere. Cupertino components take
/// bindings, as SwiftUI controls do:
///
/// ```swift
/// @Remembered var wifi = true
/// Toggle("Wi-Fi", isOn: $wifi)                 // $wifi is the MutableState: it converts to a Binding
/// Toggle("Bluetooth", isOn: viewModel.bluetooth) // any MutableState
/// Toggle("Fixed", isOn: .constant(true))
/// ```
/// Reads go through the getter, so a snapshot-state binding is tracked by the reading scope as usual.
@dynamicMemberLookup
public struct Binding<Value> {
    private let getter: () -> Value
    private let setter: (Value) -> Void
    /// The getter that registers no read (`value`).
    private let peek: () -> Value
    /// Identity for skipping: bindings to the same state compare equal.
    let identity: AnyHashable?

    public init(get: @escaping () -> Value, set: @escaping (Value) -> Void) {
        self.getter = get; self.setter = set; peek = get; identity = nil
    }

    init(get: @escaping () -> Value, set: @escaping (Value) -> Void, identity: AnyHashable?) {
        self.getter = get; self.setter = set; peek = get; self.identity = identity
    }

    private init(get: @escaping () -> Value, set: @escaping (Value) -> Void, peek: @escaping () -> Value, identity: AnyHashable?) {
        self.getter = get; self.setter = set; self.peek = peek; self.identity = identity
    }

    public init(_ state: MutableState<Value>) {
        getter = { state.value }
        setter = { state.value = $0 }
        peek = { state.untrackedValue }
        identity = ObjectIdentifier(state)
    }

    public static func constant(_ value: Value) -> Binding<Value> {
        // Equal constants are equal bindings (SwiftUI's `.constant(true)` in a provider must not look like a change).
        Binding(get: { value }, set: { _ in }, identity: (value as? AnyHashable).map { AnyHashable(ConstantIdentity(value: $0)) })
    }

    public var wrappedValue: Value {
        get { getter() }
        nonmutating set { setter(newValue) }
    }
    /// Reads without registering the read (event handlers).
    public var value: Value { peek() }

    /// A binding to a property of the value (SwiftUI's `$model.name`).
    public subscript<T>(dynamicMember keyPath: WritableKeyPath<Value, T>) -> Binding<T> {
        Binding<T>(get: { self.getter()[keyPath: keyPath] },
                   set: { var v = self.peek(); v[keyPath: keyPath] = $0; self.setter(v) },
                   peek: { self.peek()[keyPath: keyPath] },
                   identity: identity.map { AnyHashable(KeyPathIdentity(base: $0, keyPath: keyPath)) })
    }

    /// Maps to another type (e.g. Int state for a Double slider).
    public func map<T>(get g: @escaping (Value) -> T, set s: @escaping (T) -> Value) -> Binding<T> {
        Binding<T>(get: { g(self.getter()) }, set: { self.setter(s($0)) }, peek: { g(self.peek()) }, identity: nil)
    }
}

extension Binding: Equatable {
    /// Bindings created from the same MutableState are equal (so composables taking them can skip).
    public static func == (a: Binding<Value>, b: Binding<Value>) -> Bool {
        guard let x = a.identity, let y = b.identity else { return false }
        return x == y
    }
}

/// Anything a Cupertino control accepts as a binding: `Binding`, `MutableState`.
public protocol BindingConvertible<Value> {
    associatedtype Value
    var binding: Binding<Value> { get }
}

extension Binding: BindingConvertible { public var binding: Binding<Value> { self } }
extension MutableState: BindingConvertible { public var binding: Binding<T> { Binding(self) } }
#endif

#if canImport(UIKit)
/// SwiftUI's named system colors (light-mode values of UIColor.systemX; use `Theme.colors` for the
/// appearance-resolved versions).
public extension Color {
    static let orange = Color(1, 0.584, 0)
    static let purple = Color(0.686, 0.322, 0.871)
    static let pink = Color(1, 0.176, 0.333)
    static let teal = Color(0.188, 0.69, 0.78)
    static let indigo = Color(0.345, 0.337, 0.839)
    static let mint = Color(0, 0.78, 0.745)
    static let cyan = Color(0.196, 0.678, 0.902)
    static let brown = Color(0.635, 0.518, 0.369)
}
#endif

#if canImport(UIKit)
/// `.constant(x)` where a `some BindingConvertible<Value>` is expected.
public extension BindingConvertible {
    static func constant<V>(_ value: V) -> Binding<V> where Self == Binding<V> { Binding.constant(value) }
}
#endif

struct ConstantIdentity: Hashable { let value: AnyHashable }
struct KeyPathIdentity: Hashable { let base: AnyHashable; let keyPath: AnyKeyPath }
