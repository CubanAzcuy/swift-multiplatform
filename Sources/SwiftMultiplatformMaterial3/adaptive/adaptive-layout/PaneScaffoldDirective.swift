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
// Modified for SwiftMultiplatform: translated to Swift; sizes and hinge bounds are in dp.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif

/// How many panes fit, how far apart, and how wide they like to be, from the window's size class and posture.
public func calculatePaneScaffoldDirective(_ windowAdaptiveInfo: WindowAdaptiveInfo,
                                           verticalHingePolicy: HingePolicy = .AvoidSeparating) -> PaneScaffoldDirective {
    let maxHorizontalPartitions: Int
    let horizontalPartitionSpacerSize: Dp
    let defaultPanePreferredWidth: Dp
    switch windowAdaptiveInfo.windowSizeClass.minWidth {
    case DpWidthSizeClasses.Compact, DpWidthSizeClasses.Medium:
        maxHorizontalPartitions = 1; horizontalPartitionSpacerSize = 0
        defaultPanePreferredWidth = PaneScaffoldDirective.DefaultPreferredWidth
    case DpWidthSizeClasses.Expanded:
        maxHorizontalPartitions = 2; horizontalPartitionSpacerSize = 24
        defaultPanePreferredWidth = PaneScaffoldDirective.DefaultPreferredWidth
    default:
        maxHorizontalPartitions = 3; horizontalPartitionSpacerSize = 24
        defaultPanePreferredWidth = PaneScaffoldDirective.DefaultPreferredWidthXL
    }
    let maxVerticalPartitions: Int
    let verticalPartitionSpacerSize: Dp
    if windowAdaptiveInfo.windowPosture.isTabletop
        || (maxHorizontalPartitions == 1 && windowAdaptiveInfo.windowSizeClass.minHeight == DpHeightSizeClasses.Expanded) {
        maxVerticalPartitions = 2; verticalPartitionSpacerSize = 24
    } else {
        maxVerticalPartitions = 1; verticalPartitionSpacerSize = 0
    }
    return PaneScaffoldDirective(maxHorizontalPartitions: maxHorizontalPartitions, horizontalPartitionSpacerSize: horizontalPartitionSpacerSize,
                                 maxVerticalPartitions: maxVerticalPartitions, verticalPartitionSpacerSize: verticalPartitionSpacerSize,
                                 defaultPanePreferredWidth: defaultPanePreferredWidth,
                                 excludedBounds: getExcludedVerticalBounds(windowAdaptiveInfo.windowPosture, verticalHingePolicy))
}

/// The same, with two panes side by side on a medium width.
public func calculatePaneScaffoldDirectiveWithTwoPanesOnMediumWidth(_ windowAdaptiveInfo: WindowAdaptiveInfo,
                                                                    verticalHingePolicy: HingePolicy = .AvoidSeparating) -> PaneScaffoldDirective {
    let isMediumWidth = windowAdaptiveInfo.windowSizeClass.minWidth == DpWidthSizeClasses.Medium
    let isTableTop = windowAdaptiveInfo.windowPosture.isTabletop
    let d = calculatePaneScaffoldDirective(windowAdaptiveInfo, verticalHingePolicy: verticalHingePolicy)
    return d.copy(maxHorizontalPartitions: isMediumWidth ? 2 : d.maxHorizontalPartitions,
                  horizontalPartitionSpacerSize: isMediumWidth ? 24 : d.horizontalPartitionSpacerSize,
                  maxVerticalPartitions: isMediumWidth && !isTableTop ? 1 : d.maxVerticalPartitions,
                  verticalPartitionSpacerSize: isMediumWidth && !isTableTop ? 0 : d.verticalPartitionSpacerSize)
}

private func getExcludedVerticalBounds(_ posture: Posture, _ hingePolicy: HingePolicy) -> [Rect] {
    switch hingePolicy {
    case .AvoidSeparating: return posture.separatingVerticalHingeBounds
    case .AvoidOccluding: return posture.occludingVerticalHingeBounds
    case .AlwaysAvoid: return posture.allVerticalHingeBounds
    default: return []
    }
}

public struct PaneScaffoldDirective: Equatable, CustomStringConvertible {
    public let maxHorizontalPartitions: Int
    public let horizontalPartitionSpacerSize: Dp
    public let maxVerticalPartitions: Int
    public let verticalPartitionSpacerSize: Dp
    public let defaultPanePreferredWidth: Dp
    public let defaultPanePreferredHeight: Dp
    public let excludedBounds: [Rect]
    public let shouldAutoFocusCurrentDestination: Bool

    public init(maxHorizontalPartitions: Int, horizontalPartitionSpacerSize: Dp, maxVerticalPartitions: Int, verticalPartitionSpacerSize: Dp,
                defaultPanePreferredWidth: Dp, defaultPanePreferredHeight: Dp = PaneScaffoldDirective.DefaultPreferredHeight,
                excludedBounds: [Rect], shouldAutoFocusCurrentDestination: Bool = true) {
        self.maxHorizontalPartitions = maxHorizontalPartitions; self.horizontalPartitionSpacerSize = horizontalPartitionSpacerSize
        self.maxVerticalPartitions = maxVerticalPartitions; self.verticalPartitionSpacerSize = verticalPartitionSpacerSize
        self.defaultPanePreferredWidth = defaultPanePreferredWidth; self.defaultPanePreferredHeight = defaultPanePreferredHeight
        self.excludedBounds = excludedBounds; self.shouldAutoFocusCurrentDestination = shouldAutoFocusCurrentDestination
    }

    public func copy(maxHorizontalPartitions: Int? = nil, horizontalPartitionSpacerSize: Dp? = nil, maxVerticalPartitions: Int? = nil,
                     verticalPartitionSpacerSize: Dp? = nil, defaultPanePreferredWidth: Dp? = nil, excludedBounds: [Rect]? = nil,
                     defaultPanePreferredHeight: Dp? = nil) -> PaneScaffoldDirective {
        PaneScaffoldDirective(maxHorizontalPartitions: maxHorizontalPartitions ?? self.maxHorizontalPartitions,
                              horizontalPartitionSpacerSize: horizontalPartitionSpacerSize ?? self.horizontalPartitionSpacerSize,
                              maxVerticalPartitions: maxVerticalPartitions ?? self.maxVerticalPartitions,
                              verticalPartitionSpacerSize: verticalPartitionSpacerSize ?? self.verticalPartitionSpacerSize,
                              defaultPanePreferredWidth: defaultPanePreferredWidth ?? self.defaultPanePreferredWidth,
                              defaultPanePreferredHeight: defaultPanePreferredHeight ?? self.defaultPanePreferredHeight,
                              excludedBounds: excludedBounds ?? self.excludedBounds)
    }

    public static func == (a: PaneScaffoldDirective, b: PaneScaffoldDirective) -> Bool {
        a.maxHorizontalPartitions == b.maxHorizontalPartitions && a.horizontalPartitionSpacerSize == b.horizontalPartitionSpacerSize
            && a.maxVerticalPartitions == b.maxVerticalPartitions && a.verticalPartitionSpacerSize == b.verticalPartitionSpacerSize
            && a.defaultPanePreferredWidth == b.defaultPanePreferredWidth && a.defaultPanePreferredHeight == b.defaultPanePreferredHeight
            && a.excludedBounds == b.excludedBounds
    }

    public var description: String {
        "PaneScaffoldDirective(maxHorizontalPartitions=\(maxHorizontalPartitions), horizontalPartitionSpacerSize=\(horizontalPartitionSpacerSize), "
            + "maxVerticalPartitions=\(maxVerticalPartitions), verticalPartitionSpacerSize=\(verticalPartitionSpacerSize), "
            + "defaultPanePreferredWidth=\(defaultPanePreferredWidth), defaultPanePreferredHeight=\(defaultPanePreferredHeight), "
            + "number of excluded bounds=\(excludedBounds.count))"
    }

    public static let DefaultPreferredWidth: Dp = 360
    public static let DefaultPreferredWidthXL: Dp = 412
    public static let DefaultPreferredHeight: Dp = 420
    public static let Default = PaneScaffoldDirective(maxHorizontalPartitions: 1, horizontalPartitionSpacerSize: 0, maxVerticalPartitions: 1,
                                                      verticalPartitionSpacerSize: 0, defaultPanePreferredWidth: DefaultPreferredWidth,
                                                      excludedBounds: [])

    var isSinglePaneLayout: Bool { maxHorizontalPartitions == 1 }
}

/// Which hinges the panes stay off.
public struct HingePolicy: Equatable, CustomStringConvertible {
    private let value: Int
    public static let AlwaysAvoid = HingePolicy(value: 0), AvoidSeparating = HingePolicy(value: 1)
    public static let AvoidOccluding = HingePolicy(value: 2), NeverAvoid = HingePolicy(value: 3)
    public var description: String {
        "HingePolicy." + ["AlwaysAvoid", "AvoidOccludingAndSeparating", "AvoidOccludingOnly", "NeverAvoid"][value]
    }
}
#endif
