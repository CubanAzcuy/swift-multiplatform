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
// Modified for SwiftMultiplatform: translated to Swift. InspectorInfo is a value. The deprecated Modifier.inspectable only wrapped a factory; it is left out.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Says nothing about a modifier.
public let NoInspectorInfo: (inout InspectorInfo) -> Void = { _ in }

/// Whether `debugInspectorInfo` keeps what it is given. A tool that looks at modifiers turns it on before the first composition.
nonisolated(unsafe) public var isDebugInspectorInfoEnabled = false

/// What a tool can show of a value, such as a modifier.
public protocol InspectableValue {
    /// The parts of it.
    var inspectableElements: ValueElementSequence { get }
    /// A name when the type has no good one.
    var nameFallback: String? { get }
    /// Shown in place of the value itself.
    var valueOverride: Any? { get }
}
public extension InspectableValue {
    var inspectableElements: ValueElementSequence { ValueElementSequence() }
    var nameFallback: String? { nil }
    var valueOverride: Any? { nil }
}

/// A part of an inspectable value.
public struct ValueElement {
    public let name: String, value: Any?
    public init(_ name: String, _ value: Any?) { self.name = name; self.value = value }
}

/// The parts, in the order they were set.
public struct ValueElementSequence: Sequence, ExpressibleByArrayLiteral {
    private var elements: [ValueElement] = []
    public init() {}
    public init(arrayLiteral e: (String, Any)...) { elements = e.map { ValueElement($0.0, $0.1) } }
    public func makeIterator() -> IndexingIterator<[ValueElement]> { elements.makeIterator() }
    public var isEmpty: Bool { elements.isEmpty }
    /// Compose's `properties["name"] = value`. Read, it is the last one of that name.
    public subscript(name: String) -> Any? {
        get { elements.last { $0.name == name }?.value }
        set { elements.append(ValueElement(name, newValue)) }
    }
    public mutating func append(_ e: (String, Any)) { elements.append(ValueElement(e.0, e.1)) }
}

/// What a modifier element tells a tool about itself: its name and its properties, or one value.
public struct InspectorInfo: CustomStringConvertible {
    public var name: String?
    public var value: Any?
    public var properties = ValueElementSequence()
    public init() {}
    public var description: String {
        let props = properties.map { "\($0.name)=\($0.value ?? "nil")" }.joined(separator: ", ")
        return "\(name ?? "?")(\(props.isEmpty ? (value.map { "\($0)" } ?? "") : props))"
    }
}

/// Compose's InspectorValueInfo: an inspectable value out of a block that fills in an InspectorInfo.
open class InspectorValueInfo: InspectableValue {
    private let info: (inout InspectorInfo) -> Void
    private lazy var values: InspectorInfo = { var i = InspectorInfo(); info(&i); return i }()
    public init(_ info: @escaping (inout InspectorInfo) -> Void) { self.info = info }
    open var nameFallback: String? { values.name }
    open var valueOverride: Any? { values.value }
    open var inspectableElements: ValueElementSequence { values.properties }
}

/// `definitions`, or nothing when no tool looks.
public func debugInspectorInfo(_ definitions: @escaping (inout InspectorInfo) -> Void) -> (inout InspectorInfo) -> Void {
    isDebugInspectorInfoEnabled ? definitions : NoInspectorInfo
}
#endif
