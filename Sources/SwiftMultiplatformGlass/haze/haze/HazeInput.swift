// Copyright 2026, Christopher Banes and the Haze project contributors
// SPDX-License-Identifier: Apache-2.0

// Modified for SwiftMultiplatform: translated to Swift. A source that goes away is no longer drawn: there is no `retention`.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// What an effect works on.
public enum HazeInput {
    /// Content marked with `Modifier.hazeSource(state)`.
    case sources(HazeState, selection: HazeSourceSelection = .behind)
    /// The content of the effect's own element.
    case content

    /// Whether an effect over `other` shows the same.
    func isSame(as other: HazeInput) -> Bool {
        switch (self, other) {
        case (.content, .content): true
        case let (.sources(a, x), .sources(b, y)): a === b && x.isSame(as: y)
        default: false
        }
    }
}

/// What is known about a source when picking.
public struct HazeSourceMetadata {
    public let key: AnyHashable?
    public let zIndex: CGFloat
}

/// Which sources an effect draws.
public struct HazeSourceSelection {
    let all: Bool, matches: (HazeSourceMetadata) -> Bool
    /// Tells the two fixed selections apart; nil for one with a predicate, which can't be compared.
    let id: Int?
    func isSame(as other: HazeSourceSelection) -> Bool { id != nil && id == other.id }
    /// Sources behind the effect: outside a source all of them, inside one those with a lower `zIndex`.
    public static let behind = HazeSourceSelection(all: false, matches: { _ in true }, id: 0)
    /// Every source, whatever its place.
    public static let all = HazeSourceSelection(all: true, matches: { _ in true }, id: 1)
    /// Only those that `predicate` accepts too.
    public func `where`(_ predicate: @escaping (HazeSourceMetadata) -> Bool) -> HazeSourceSelection {
        HazeSourceSelection(all: all, matches: { [matches] in matches($0) && predicate($0) }, id: nil)
    }
}
#endif
