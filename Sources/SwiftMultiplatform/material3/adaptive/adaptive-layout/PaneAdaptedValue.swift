/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Not here yet: dragging a levitated pane to resize it.
#if canImport(UIKit) || os(Android) || os(Linux)
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif

/// What a pane has become: expanded, hidden, under another pane, or floating above them.
public enum PaneAdaptedValue: Equatable, CustomStringConvertible {
    case expanded
    case hidden
    case reflowed(reflowUnder: ThreePaneScaffoldRole)
    case levitated(alignment: Alignment, scrim: (() -> Void)?)

    public static let Expanded = PaneAdaptedValue.expanded
    public static let Hidden = PaneAdaptedValue.hidden

    /// Scrims are compared by whether there is one: a closure has no identity.
    public static func == (a: PaneAdaptedValue, b: PaneAdaptedValue) -> Bool {
        switch (a, b) {
        case (.expanded, .expanded), (.hidden, .hidden): return true
        case let (.reflowed(x), .reflowed(y)): return x == y
        case let (.levitated(x, s), .levitated(y, t)): return x == y && (s == nil) == (t == nil)
        default: return false
        }
    }

    public var description: String {
        switch self {
        case .expanded: return "PaneAdaptedValue[Expanded]"
        case .hidden: return "PaneAdaptedValue[Hidden]"
        case .reflowed(let role): return "PaneAdaptedValue[Reflowed to \(role)]"
        case let .levitated(alignment, scrim): return "PaneAdaptedValue[Levitated with \(alignment) and scrim=\(scrim != nil)]"
        }
    }

    var isLevitated: Bool { if case .levitated = self { return true }; return false }
    var isReflowed: Bool { if case .reflowed = self { return true }; return false }
    var scrim: (() -> Void)? { if case let .levitated(_, s) = self { return s }; return nil }
}
#endif
