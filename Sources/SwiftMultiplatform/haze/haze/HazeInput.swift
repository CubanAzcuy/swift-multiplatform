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

/// What an effect works on.
public enum HazeInput {
    /// Content marked with `Modifier.hazeSource(state)`.
    case sources(HazeState, selection: HazeSourceSelection = .behind)
    /// The content of the effect's own element.
    case content
}

/// What is known about a source when picking.
public struct HazeSourceMetadata {
    public let key: AnyHashable?
    public let zIndex: CGFloat
}

/// Which sources an effect draws.
public struct HazeSourceSelection {
    let all: Bool, matches: (HazeSourceMetadata) -> Bool
    /// Sources behind the effect: outside a source all of them, inside one those with a lower `zIndex`.
    public static let behind = HazeSourceSelection(all: false) { _ in true }
    /// Every source, whatever its place.
    public static let all = HazeSourceSelection(all: true) { _ in true }
    /// Only those that `predicate` accepts too.
    public func `where`(_ predicate: @escaping (HazeSourceMetadata) -> Bool) -> HazeSourceSelection {
        HazeSourceSelection(all: all) { [matches] in matches($0) && predicate($0) }
    }
}
#endif
