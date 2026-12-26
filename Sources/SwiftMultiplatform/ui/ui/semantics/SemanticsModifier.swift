/*
 * Copyright 2019 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: translated from Kotlin.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's SemanticsModifierNode.
public protocol SemanticsModifierNode: ModifierNode {
    var shouldMergeDescendantSemantics: Bool { get }
    var shouldClearDescendantSemantics: Bool { get }
    func applySemantics(_ receiver: SemanticsPropertyReceiver)
    /// False for a node that only decorates (a clip, a border): the element's bounds are another's.
    var isImportantForBounds: Bool { get }
}
public extension SemanticsModifierNode {
    var shouldMergeDescendantSemantics: Bool { false }
    var shouldClearDescendantSemantics: Bool { false }
    var isImportantForBounds: Bool { true }
}

/// Compose's SemanticsModifier: what an element of the chain declares, read without composing it.
public protocol SemanticsModifier { var semanticsConfiguration: SemanticsConfiguration { get } }

final class CoreSemanticsNode: ModifierNode, SemanticsModifierNode {
    var merge: Bool
    var clear: Bool
    var block: (SemanticsPropertyReceiver) -> Void
    init(merge: Bool, clear: Bool, block: @escaping (SemanticsPropertyReceiver) -> Void) {
        self.merge = merge; self.clear = clear; self.block = block
    }
    var shouldMergeDescendantSemantics: Bool { merge }
    var shouldClearDescendantSemantics: Bool { clear }
    func applySemantics(_ receiver: SemanticsPropertyReceiver) { block(receiver) }
}

struct SemanticsElement: ModifierNodeElement, SemanticsModifier {
    let merge: Bool
    let clear: Bool
    let block: Lambda<(SemanticsPropertyReceiver) -> Void>
    /// The memoized box is reused per call site; its generation changes when recomposition passed a new
    /// closure (Compose compares the lambda instance). Without it a slider's value or a toggle's state
    /// never reached accessibility after the first composition.
    let generation: Int
    init(merge: Bool, clear: Bool, block: Lambda<(SemanticsPropertyReceiver) -> Void>) {
        self.merge = merge; self.clear = clear; self.block = block; generation = block.generation
    }
    var semanticsConfiguration: SemanticsConfiguration {
        let c = SemanticsConfiguration()
        c.isMergingSemanticsOfDescendants = merge; c.isClearingSemantics = clear
        block.fn(c)
        return c
    }
    func create() -> CoreSemanticsNode { CoreSemanticsNode(merge: merge, clear: clear, block: { [block] in block.fn($0) }) }
    func update(_ node: CoreSemanticsNode) {
        node.merge = merge; node.clear = clear
        node.block = { [block] in block.fn($0) }
        node.invalidateSemantics()
    }
}

public extension Modifier {
    /// Compose's `Modifier.semantics(mergeDescendants) { … }`.
    __consuming func semantics(mergeDescendants: Bool = false,
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                   _ properties: @escaping (SemanticsPropertyReceiver) -> Void) -> Modifier {
        then(SemanticsElement(merge: mergeDescendants, clear: false, block: memoLambda(file, line, column, properties)))
    }
    /// Compose's `clearAndSetSemantics { }`: descendants' semantics are replaced by these.
    __consuming func clearAndSetSemantics(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                              _ properties: @escaping (SemanticsPropertyReceiver) -> Void) -> Modifier {
        then(SemanticsElement(merge: false, clear: true, block: memoLambda(file, line, column, properties)))
    }
    /// `testTag` (UI tests find elements by it; also the accessibilityIdentifier).
    __consuming func testTag(_ tag: String) -> Modifier { semantics { $0.testTag = tag } }
}
#endif
