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
// Modified for SwiftMultiplatform: translated to Swift: a style is a struct holding its blocks, so then() and equality are the joined lists (no Dual/Combined classes).
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public protocol CommonStyleScope: CustomStyleScope, AnimateStyleScope, StyleStateScope, NestedStyleProviderStyleScope,
    NestedStyleConsumerStyleScope, StyleLayerScope {}

public extension CommonStyleScope {
    func apply(_ style: CommonStyle) { style.applyStyle(self) }
}

public struct CommonStyle: CustomStyle, Equatable {
    private final class Block {
        let run: (CommonStyleScope) -> Void
        init(_ run: @escaping (CommonStyleScope) -> Void) { self.run = run }
    }
    private let blocks: [Block]
    private init(blocks: [Block]) { self.blocks = blocks }
    public init(_ block: @escaping (CommonStyleScope) -> Void) { blocks = [Block(block)] }
    public init(_ style1: CommonStyle, _ style2: CommonStyle, _ styles: CommonStyle...) {
        blocks = ([style1, style2] + styles).flatMap(\.blocks)
    }
    /// The empty style (Kotlin's `CommonStyle` companion).
    public static var Empty: CommonStyle { CommonStyle(blocks: []) }
    public var isEmpty: Bool { blocks.isEmpty }

    public func applyStyle(_ scope: CommonStyleScope) { for block in blocks { block.run(scope) } }
    public func then(_ other: CommonStyle) -> CommonStyle { CommonStyle(blocks: blocks + other.blocks) }
    public static func == (a: CommonStyle, b: CommonStyle) -> Bool { a.blocks.elementsEqual(b.blocks, by: ===) }
}
#endif
