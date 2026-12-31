/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// An element that gives what lies on it colours of its own: Liquid Glass's ink (Cupertino).
package protocol ContentInkElement { func ink(_ content: () -> Void) }

extension Modifier {
    /// What a layout with this modifier holds, with the colours its ink element gives.
    @inline(__always) func withGlassInk(_ content: () -> Void) {
        if let e = inkElement { e.ink(content) } else { content() }
    }
    private var inkElement: (any ContentInkElement)? {
        guard kinds.contains(.glassInk) else { return nil }
        for case .node(let n) in elements.reversed() { if let e = n.element((any ContentInkElement).self) { return e } }
        return nil
    }
}

// Layout containers are inline (not restartable), as in Compose: state read in their content
// invalidates the enclosing restartable function, whose unchanged children then skip.

public func Box(_ modifier: Modifier = .empty, contentAlignment: Alignment = .topStart,
                propagateMinConstraints: Bool = false,
                file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                content: () -> Void = {}) {
    let key = siteKey(file, line, column), modifier = modifier.materialized(key)
    emitNode(key, .box(contentAlignment, propagateMin: propagateMinConstraints),
             update: { $0.setModifier(modifier) }) { modifier.withGlassInk(content) }
}

/// Defaults match Compose: `Arrangement.start`, `verticalAlignment: .top`.
public func Row(_ modifier: Modifier = .empty, horizontalArrangement: Arrangement = .start,
                verticalAlignment: VAlign = .top,
                file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                content: () -> Void) {
    let key = siteKey(file, line, column), modifier = modifier.materialized(key)
    emitNode(key, .row(horizontalArrangement, align: verticalAlignment),
             update: { $0.setModifier(modifier) }) { modifier.withGlassInk(content) }
}

/// Shorthand for `horizontalArrangement: .spacedBy(spacing)`.
public func Row(_ modifier: Modifier = .empty, spacing: CGFloat, verticalAlignment: VAlign = .top,
                file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                content: () -> Void) {
    Row(modifier, horizontalArrangement: .spacedBy(spacing), verticalAlignment: verticalAlignment,
        file: file, line: line, column: column, content: content)
}

/// Defaults match Compose: `Arrangement.top`, `horizontalAlignment: .start`.
public func Column(_ modifier: Modifier = .empty, verticalArrangement: Arrangement = .top,
                   horizontalAlignment: HAlign = .start,
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                   content: () -> Void) {
    let key = siteKey(file, line, column), modifier = modifier.materialized(key)
    emitNode(key, .column(verticalArrangement, align: horizontalAlignment),
             update: { $0.setModifier(modifier) }) { modifier.withGlassInk(content) }
}

/// Shorthand for `verticalArrangement: .spacedBy(spacing)`.
public func Column(_ modifier: Modifier = .empty, spacing: CGFloat, horizontalAlignment: HAlign = .start,
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                   content: () -> Void) {
    Column(modifier, verticalArrangement: .spacedBy(spacing), horizontalAlignment: horizontalAlignment,
           file: file, line: line, column: column, content: content)
}

public func Spacer(_ modifier: Modifier = .empty, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let key = siteKey(file, line, column), modifier = modifier.materialized(key)
    emitNode(key, .spacer, update: { $0.setModifier(modifier) }, content: {})
}
#endif
