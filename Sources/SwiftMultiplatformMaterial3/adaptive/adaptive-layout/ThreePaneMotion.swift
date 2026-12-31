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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

public struct ThreePaneMotion: Equatable {
    private let primaryPaneMotion, secondaryPaneMotion, tertiaryPaneMotion: PaneMotion
    init(_ primary: PaneMotion, _ secondary: PaneMotion, _ tertiary: PaneMotion) {
        primaryPaneMotion = primary; secondaryPaneMotion = secondary; tertiaryPaneMotion = tertiary
    }
    public subscript(role: ThreePaneScaffoldRole) -> PaneMotion {
        switch role {
        case .primary: return primaryPaneMotion
        case .secondary: return secondaryPaneMotion
        case .tertiary: return tertiaryPaneMotion
        }
    }
    public static let NoMotion = ThreePaneMotion(.NoMotion, .NoMotion, .NoMotion)
}

private final class MotionRef { var value = ThreePaneMotion.NoMotion }

extension ThreePaneScaffoldState {
    /// The panes' motions; they only change when the scaffold's state does.
    func calculateThreePaneMotion(_ ltrPaneOrder: ThreePaneScaffoldHorizontalOrder) -> ThreePaneMotion {
        let result = remember { MotionRef() }
        let current = currentState, target = targetState
        if current != target {
            let motions = calculatePaneMotion(current, target, ltrPaneOrder)
            result.value = ThreePaneMotion(motions[ltrPaneOrder.indexOf(.Primary)], motions[ltrPaneOrder.indexOf(.Secondary)],
                                           motions[ltrPaneOrder.indexOf(.Tertiary)])
        }
        return result.value
    }
}

public final class ThreePaneScaffoldMotionDataProvider: PaneScaffoldMotionDataProvider {
    private var ltrOrder = ThreePaneScaffoldHorizontalOrder(.Secondary, .Primary, .Tertiary)
    private let primary = PaneMotionData(), secondary = PaneMotionData(), tertiary = PaneMotionData()
    weak var scaffoldState: (any ThreePaneScaffoldState)?
    lazy var predictiveBackScaleState = PredictiveBackScaleState()
    public var scaffoldSize = CGSize.zero
    public var count: Int { 3 }
    public func getRoleAt(_ index: Int) -> ThreePaneScaffoldRole { ltrOrder[index] }
    public subscript(role: ThreePaneScaffoldRole) -> PaneMotionData {
        switch role {
        case .primary: return primary
        case .secondary: return secondary
        case .tertiary: return tertiary
        }
    }

    func update(_ threePaneMotion: ThreePaneMotion, _ ltrOrder: ThreePaneScaffoldHorizontalOrder) {
        self.ltrOrder = ltrOrder
        for role in [ThreePaneScaffoldRole.Primary, .Secondary, .Tertiary] {
            self[role].motion = threePaneMotion[role]
            self[role].isOriginSizeAndPositionSet = false
        }
    }
}
#endif
