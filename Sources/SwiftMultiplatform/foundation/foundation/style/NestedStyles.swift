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
// Modified for SwiftMultiplatform: 
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public final class NestedStyleKey: Hashable, CustomStringConvertible {
    private let label: String
    public init(_ label: String) { self.label = label }
    public static func == (a: NestedStyleKey, b: NestedStyleKey) -> Bool { a === b }
    public func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
    public var description: String {
        let id = "NestedStyleKey@\(ObjectIdentifier(self).hashValue)"
        return label.isEmpty ? id : "\(id)(label = \(label))"
    }
}

public protocol NestedStyleProviderStyleScope {
    func provideNestedStyle(_ key: NestedStyleKey, _ style: CommonStyle)
}

public protocol NestedStyleConsumerStyleScope {
    func applyNestedStyle(_ key: NestedStyleKey)
}
#endif
