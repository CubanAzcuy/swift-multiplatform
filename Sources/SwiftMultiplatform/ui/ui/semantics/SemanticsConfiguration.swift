/*
 * Copyright 2019 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: translated from Kotlin; the typed receiver properties are members of the configuration itself.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What `Modifier.semantics { }` writes to (Compose's SemanticsPropertyReceiver): the configuration itself here.
public typealias SemanticsPropertyReceiver = SemanticsConfiguration

/// Compose's SemanticsConfiguration: the properties and actions of one semantics node, by key.
public final class SemanticsConfiguration: Sequence {
    private var keys: [AnySemanticsPropertyKey] = []
    private var props: [ObjectIdentifier: Any] = [:]

    public var isMergingSemanticsOfDescendants = false
    public var isClearingSemantics = false

    /// Chain position of the first modifier that declared semantics: the node's bounds are that
    /// modifier's (Compose: a semantics modifier after `padding` excludes the padding).
    var boundsElementIndex: Int?
    /// The text inside a text field: the field itself says what it holds.
    var isInsideField = false
    /// Its onClick comes from a tap gesture alone, which Compose does not have in semantics.
    var isTapTarget = false

    public init() {}

    public subscript<T>(_ key: SemanticsPropertyKey<T>) -> T {
        get {
            guard let v = props[ObjectIdentifier(key)] else {
                preconditionFailure("Key not present: \(key) - consider getOrElse or getOrNull")
            }
            return v as! T
        }
        set { set(key, newValue) }
    }
    public func getOrNull<T>(_ key: SemanticsPropertyKey<T>) -> T? { props[ObjectIdentifier(key)].map { $0 as! T } }
    public func getOrElse<T>(_ key: SemanticsPropertyKey<T>, _ defaultValue: () -> T) -> T { getOrNull(key) ?? defaultValue() }
    public func getOrElseNullable<T>(_ key: SemanticsPropertyKey<T>, _ defaultValue: () -> T?) -> T? { getOrNull(key) ?? defaultValue() }
    public func contains<T>(_ key: SemanticsPropertyKey<T>) -> Bool { props[ObjectIdentifier(key)] != nil }

    public func makeIterator() -> AnyIterator<(key: AnySemanticsPropertyKey, value: Any)> {
        var i = 0
        return AnyIterator {
            guard i < self.keys.count else { return nil }
            let k = self.keys[i]; i += 1
            return (k, self.props[ObjectIdentifier(k)]!)
        }
    }

    /// An action set again without a label (or without a lambda) keeps the one it had.
    public func set<T>(_ key: SemanticsPropertyKey<T>, _ value: T) {
        if let action = value as? any AnyAccessibilityAction, let previous = props[ObjectIdentifier(key)] {
            put(key, action.filled(from: previous))
        } else {
            put(key, value)
        }
    }
    private func put(_ key: AnySemanticsPropertyKey, _ value: Any) {
        if props.updateValue(value, forKey: ObjectIdentifier(key)) == nil { keys.append(key) }
    }
    func remove(_ key: AnySemanticsPropertyKey) {
        if props.removeValue(forKey: ObjectIdentifier(key)) != nil { keys.removeAll { $0 === key } }
    }
    /// nil removes the property (the typed receiver properties are optional in Swift).
    func update<T>(_ key: SemanticsPropertyKey<T>, _ value: T?) {
        if let value { set(key, value) } else { remove(key) }
    }

    func containsImportantForAccessibility() -> Bool { keys.contains { $0.isImportantForAccessibility } }
    var accessibilityExtraKeys: [AnySemanticsPropertyKey] { keys.filter { $0.accessibilityExtraKey != nil } }

    func mergeChild(_ child: SemanticsConfiguration) {
        for (key, nextValue) in child {
            if let merged = key.mergeValues(props[ObjectIdentifier(key)], nextValue) { put(key, merged) }
        }
    }

    func collapsePeer(_ peer: SemanticsConfiguration) {
        if peer.isMergingSemanticsOfDescendants { isMergingSemanticsOfDescendants = true }
        if peer.isClearingSemantics { isClearingSemantics = true }
        for (key, nextValue) in peer {
            if let value = props[ObjectIdentifier(key)] {
                if let action = value as? any AnyAccessibilityAction { put(key, action.filled(from: nextValue)) }
            } else {
                put(key, nextValue)
            }
        }
    }

    public func copy() -> SemanticsConfiguration {
        let copy = SemanticsConfiguration()
        copy.isMergingSemanticsOfDescendants = isMergingSemanticsOfDescendants
        copy.isClearingSemantics = isClearingSemantics
        copy.boundsElementIndex = boundsElementIndex
        copy.isInsideField = isInsideField
        copy.keys = keys
        copy.props = props
        return copy
    }
}

extension SemanticsConfiguration: Equatable, CustomStringConvertible {
    /// Values that can't be compared (lambdas) are equal only as the same object.
    public static func == (a: SemanticsConfiguration, b: SemanticsConfiguration) -> Bool {
        guard a.isMergingSemanticsOfDescendants == b.isMergingSemanticsOfDescendants,
              a.isClearingSemantics == b.isClearingSemantics, a.props.count == b.props.count else { return false }
        func same<E: Equatable>(_ x: E, _ y: Any) -> Bool { (y as? E) == x }
        return a.props.allSatisfy { id, x in
            guard let y = b.props[id] else { return false }
            if x is Void { return y is Void }         // a plain mark, such as Heading
            if let x = x as? any Equatable { return same(x, y) }
            if type(of: x) is AnyClass { return (x as AnyObject) === (y as AnyObject) }
            return false
        }
    }
    public var description: String {
        var parts: [String] = []
        if isMergingSemanticsOfDescendants { parts.append("mergeDescendants=true") }
        if isClearingSemantics { parts.append("isClearingSemantics=true") }
        parts += map { "\($0.key.name) : \($0.value)" }
        return "SemanticsConfiguration{ \(parts.joined(separator: ", ")) }"
    }
}
#endif
