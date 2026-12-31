/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif

public func calculateThreePaneScaffoldValue<T>(maxHorizontalPartitions: Int, adaptStrategies: ThreePaneScaffoldAdaptStrategies,
                                               currentDestination: ThreePaneScaffoldDestinationItem<T>?,
                                               maxVerticalPartitions: Int = 1) -> ThreePaneScaffoldValue {
    calculateThreePaneScaffoldValue(maxHorizontalPartitions: maxHorizontalPartitions, adaptStrategies: adaptStrategies,
                                    destinationHistory: currentDestination.map { [$0] } ?? [], maxVerticalPartitions: maxVerticalPartitions)
}

/// The panes to show: the latest destinations first, then primary, secondary and tertiary, as far as the partitions go.
public func calculateThreePaneScaffoldValue<T>(maxHorizontalPartitions: Int, adaptStrategies: ThreePaneScaffoldAdaptStrategies,
                                               destinationHistory: [ThreePaneScaffoldDestinationItem<T>],
                                               maxVerticalPartitions: Int = 1) -> ThreePaneScaffoldValue {
    var expandedCount = 0
    var adapted: [ThreePaneScaffoldRole: PaneAdaptedValue] = [:]
    let roles: [ThreePaneScaffoldRole] = [.Primary, .Secondary, .Tertiary]
    var checkReflowedPane = maxHorizontalPartitions == 1 && maxVerticalPartitions > 1
        && roles.contains { if case .reflow = adaptStrategies[$0] { return true }; return false }

    let currentDestination = destinationHistory.last

    // Only levitate a pane when it is the current destination
    if let pane = currentDestination?.pane, case let .levitate(alignment, scrim, drag) = adaptStrategies[pane] {
        adapted[pane] = .levitated(alignment: alignment, scrim: scrim, dragToResizeState: drag)
    }

    for pane in destinationHistory.reversed().map(\.pane) + roles {
        let hasAvailablePartition = expandedCount < maxHorizontalPartitions
        if !hasAvailablePartition && !checkReflowedPane { break }
        if adapted[pane] != nil { continue }
        var reflowedPane: ThreePaneScaffoldRole?
        var anchorPane = pane
        var anchorPaneValue: PaneAdaptedValue?
        if checkReflowedPane, case let .reflow(under) = adaptStrategies[pane] {
            reflowedPane = pane
            anchorPane = under
            anchorPaneValue = adapted[anchorPane]
        }
        switch anchorPaneValue {
        case nil:
            if case .levitate = adaptStrategies[anchorPane] { continue }      // the anchor pane can only be levitated
            if !hasAvailablePartition { continue }
            adapted[anchorPane] = .expanded                                   // expand the anchor pane to reflow the pane
            expandedCount += 1
        case .expanded?: break
        default: continue
        }
        if let reflowedPane {
            adapted[reflowedPane] = .reflowed(reflowUnder: anchorPane)
            checkReflowedPane = false
        }
    }
    return ThreePaneScaffoldValue(primary: adapted[.Primary] ?? .Hidden, secondary: adapted[.Secondary] ?? .Hidden,
                                  tertiary: adapted[.Tertiary] ?? .Hidden, currentDestination: currentDestination?.pane)
}

public struct ThreePaneScaffoldValue: PaneScaffoldValue, PaneExpansionStateKeyProvider, CustomStringConvertible {
    public let primary: PaneAdaptedValue
    public let secondary: PaneAdaptedValue
    public let tertiary: PaneAdaptedValue
    let currentDestination: ThreePaneScaffoldRole?

    public init(primary: PaneAdaptedValue, secondary: PaneAdaptedValue, tertiary: PaneAdaptedValue) {
        self.init(primary: primary, secondary: secondary, tertiary: tertiary, currentDestination: nil)
    }
    init(primary: PaneAdaptedValue, secondary: PaneAdaptedValue, tertiary: PaneAdaptedValue, currentDestination: ThreePaneScaffoldRole?) {
        self.primary = primary; self.secondary = secondary; self.tertiary = tertiary; self.currentDestination = currentDestination
    }

    var expandedCount: Int { [primary, secondary, tertiary].filter { $0 == .Expanded }.count }

    public var paneExpansionStateKey: PaneExpansionStateKey {
        if expandedCount != 2 { return .Default }
        let expanded = [ThreePaneScaffoldRole.Primary, .Secondary, .Tertiary].filter { self[$0] == .Expanded }
        return .twoPane(expanded[0], expanded[1])
    }

    public static func == (a: ThreePaneScaffoldValue, b: ThreePaneScaffoldValue) -> Bool {
        a.primary == b.primary && a.secondary == b.secondary && a.tertiary == b.tertiary
    }

    public subscript(role: ThreePaneScaffoldRole) -> PaneAdaptedValue {
        switch role {
        case .primary: return primary
        case .secondary: return secondary
        case .tertiary: return tertiary
        }
    }

    public var description: String { "ThreePaneScaffoldValue(primary=\(primary), secondary=\(secondary), tertiary=\(tertiary))" }

    func isInteractable(_ role: ThreePaneScaffoldRole) -> Bool {
        switch self[role] {
        case .hidden: return false
        case .levitated: return true
        default: return [primary, secondary, tertiary].allSatisfy { $0.scrim == nil }      // nothing under a scrim
        }
    }
}
#endif
