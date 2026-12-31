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
// Modified for SwiftMultiplatform: translated to Swift; offsets and sizes are in dp.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

/// What the default pane motions need to know about every pane: where it was and where it goes.
public protocol PaneScaffoldMotionDataProvider: AnyObject {
    associatedtype Role: PaneScaffoldRole
    var scaffoldSize: CGSize { get }
    var count: Int { get }
    func getRoleAt(_ index: Int) -> Role
    subscript(role: Role) -> PaneMotionData { get }
}

public extension PaneScaffoldMotionDataProvider {
    /// The data of the pane at `index`, left to right.
    subscript(index: Int) -> PaneMotionData { self[getRoleAt(index)] }
    func forEach(_ action: (Role, PaneMotionData) -> Void) {
        for i in 0..<count { let role = getRoleAt(i); action(role, self[role]) }
    }
    func forEachReversed(_ action: (Role, PaneMotionData) -> Void) {
        for i in stride(from: count - 1, through: 0, by: -1) { let role = getRoleAt(i); action(role, self[role]) }
    }

    /// Where panes entering from the left start: past the spacer of the panes next to them.
    internal var slideInFromLeftOffset: CGFloat {
        var previousPane: PaneMotionData?
        for i in stride(from: count - 1, through: 0, by: -1) {
            let it = self[getRoleAt(i)]
            if it.motion == .EnterFromLeft || it.motion == .EnterFromLeftDelayed { return -(previousPane?.targetLeft ?? it.targetRight) }
            if it.motion.type == .Shown || it.motion.type == .Entering { previousPane = it }
        }
        return 0
    }
    internal var slideInFromRightOffset: CGFloat {
        var previousPane: PaneMotionData?
        for i in 0..<count {
            let it = self[getRoleAt(i)]
            if it.motion == .EnterFromRight || it.motion == .EnterFromRightDelayed { return scaffoldSize.width - (previousPane?.targetRight ?? it.targetLeft) }
            if it.motion.type == .Shown || it.motion.type == .Entering { previousPane = it }
        }
        return 0
    }
    internal var slideOutToLeftOffset: CGFloat {
        var previousPane: PaneMotionData?
        for i in stride(from: count - 1, through: 0, by: -1) {
            let it = self[getRoleAt(i)]
            if it.motion == .ExitToLeft { return -(previousPane?.currentLeft ?? it.currentRight) }
            if it.motion.type == .Shown || it.motion.type == .Exiting { previousPane = it }
        }
        return 0
    }
    internal var slideOutToRightOffset: CGFloat {
        var previousPane: PaneMotionData?
        for i in 0..<count {
            let it = self[getRoleAt(i)]
            if it.motion == .ExitToRight { return scaffoldSize.width - (previousPane?.currentRight ?? it.currentLeft) }
            if it.motion.type == .Shown || it.motion.type == .Exiting { previousPane = it }
        }
        return 0
    }
    internal func getHiddenPaneCurrentLeft(_ role: Role) -> CGFloat {
        var currentLeft: CGFloat = 0
        for i in 0..<count {
            let paneRole = getRoleAt(i), data = self[paneRole]
            if paneRole == role { return currentLeft }
            if data.motion.type == .Shown || data.motion.type == .Exiting { currentLeft = data.currentRight }
        }
        return currentLeft
    }
    internal func getHidingPaneTargetLeft(_ role: Role) -> CGFloat {
        var targetLeft: CGFloat = 0
        for i in 0..<count {
            let paneRole = getRoleAt(i), data = self[paneRole]
            if paneRole == role { return targetLeft }
            if data.motion.type == .Shown || data.motion.type == .Entering { targetLeft = data.targetRight }
        }
        return targetLeft
    }

    func calculateDefaultEnterTransition(_ role: Role) -> EnterTransition {
        switch self[role].motion {
        case .EnterFromLeft:
            return slideInHorizontally(animationSpec: PaneMotionDefaults.OffsetAnimationSpec) { [unowned self] _ in slideInFromLeftOffset }
        case .EnterFromLeftDelayed:
            return slideInHorizontally(animationSpec: PaneMotionDefaults.DelayedOffsetAnimationSpec) { [unowned self] _ in slideInFromLeftOffset }
        case .EnterFromRight:
            return slideInHorizontally(animationSpec: PaneMotionDefaults.OffsetAnimationSpec) { [unowned self] _ in slideInFromRightOffset }
        case .EnterFromRightDelayed:
            return slideInHorizontally(animationSpec: PaneMotionDefaults.DelayedOffsetAnimationSpec) { [unowned self] _ in slideInFromRightOffset }
        case .EnterWithExpand:
            return expandHorizontally(animationSpec: PaneMotionDefaults.SizeAnimationSpec, expandFrom: .center)
                + slideInHorizontally(animationSpec: PaneMotionDefaults.OffsetAnimationSpec) { [unowned self] _ in
                    getHiddenPaneCurrentLeft(role) - self[role].targetLeft
                }
        case .EnterAsModal: return fadeIn(animationSpec: PaneMotionDefaults.VisibilityAnimationSpec)
        default: return .None
        }
    }

    func calculateDefaultExitTransition(_ role: Role) -> ExitTransition {
        switch self[role].motion {
        case .ExitToLeft:
            return slideOutHorizontally(animationSpec: PaneMotionDefaults.OffsetAnimationSpec) { [unowned self] _ in slideOutToLeftOffset }
        case .ExitToRight:
            return slideOutHorizontally(animationSpec: PaneMotionDefaults.OffsetAnimationSpec) { [unowned self] _ in slideOutToRightOffset }
        case .ExitWithShrink:
            return shrinkHorizontally(animationSpec: PaneMotionDefaults.SizeAnimationSpec, shrinkTowards: .center)
                + slideOutHorizontally(animationSpec: PaneMotionDefaults.OffsetAnimationSpec) { [unowned self] _ in
                    getHidingPaneTargetLeft(role) - self[role].currentLeft
                }
        case .ExitAsModal: return fadeOut(animationSpec: PaneMotionDefaults.VisibilityAnimationSpec)
        default: return .None
        }
    }
}

public typealias PaneAnimationSpec = AnimationSpec

public enum PaneMotionDefaults {
    // Compose's visibility thresholds are one pixel; half a point on Apple.
    #if os(Android) || os(Linux)
    private static var threshold: Float { Float(1 / PixelGrid.scale) }
    #else
    private static let threshold: Float = 0.5
    #endif
    public static var AnimationSpec: PaneAnimationSpec { .spring(dampingRatio: 0.8, stiffness: 380, visibilityThreshold: threshold) }
    public static var DelayedAnimationSpec: PaneAnimationSpec { .delayedSpring(dampingRatio: 0.8, stiffness: 380, delayedRatio: 0.1, visibilityThreshold: threshold) }
    public static let VisibilityAnimationSpec = PaneAnimationSpec.spring(dampingRatio: 0.8, stiffness: 380)
    public static var OffsetAnimationSpec: PaneAnimationSpec { AnimationSpec }
    public static var SizeAnimationSpec: PaneAnimationSpec { AnimationSpec }
    public static var DelayedOffsetAnimationSpec: PaneAnimationSpec { DelayedAnimationSpec }
    public static var DelayedSizeAnimationSpec: PaneAnimationSpec { DelayedAnimationSpec }
}

public final class PaneMotionData {
    private let motionState = mutableStateOf(PaneMotion.NoMotion)
    public var motion: PaneMotion {
        get { motionState.value }
        set { if motionState.untrackedValue != newValue { motionState.value = newValue } }
    }
    public internal(set) var originSize = CGSize.zero
    public internal(set) var originPosition = CGPoint.zero
    public internal(set) var targetSize = CGSize.zero
    public internal(set) var targetPosition = CGPoint.zero
    var zIndex: CGFloat = 0
    var isOriginSizeAndPositionSet = false
    var isTargetSizeAndPositionSet = false
    init() {}

    var targetLeft: CGFloat { targetPosition.x }
    var targetRight: CGFloat { targetPosition.x + targetSize.width }
    var currentLeft: CGFloat { originPosition.x }
    var currentRight: CGFloat { originPosition.x + originSize.width }
}

/// How one pane moves when the scaffold's value changes.
public struct PaneMotion: Equatable, CustomStringConvertible {
    public struct Kind: Equatable, CustomStringConvertible {
        public let value: Int
        public static let Hidden = Kind(value: 0), Exiting = Kind(value: 1), Entering = Kind(value: 2)
        public static let Shown = Kind(value: 3), ExitingModal = Kind(value: 5), EnteringModal = Kind(value: 6)
        public var description: String {
            let names = [0: "Hidden", 1: "Exiting", 2: "Entering", 3: "Shown", 5: "ExitingModal", 6: "EnteringModal"]
            return "PaneMotion.Kind[\(names[value] ?? "Unknown value=\(value)")]"
        }
        static func calculate(_ previousValue: PaneAdaptedValue, _ currentValue: PaneAdaptedValue) -> Kind {
            let wasShown = previousValue != .Hidden, isShown = currentValue != .Hidden
            let levitated = previousValue.isLevitated || currentValue.isLevitated
            if wasShown && isShown { return .Shown }
            if !wasShown && !isShown { return .Hidden }
            if wasShown { return levitated ? .ExitingModal : .Exiting }
            return levitated ? .EnteringModal : .Entering
        }
    }

    private let name: String
    public let type: Kind
    public var description: String { name }
    public static func == (a: PaneMotion, b: PaneMotion) -> Bool { a.name == b.name }

    public static let NoMotion = PaneMotion(name: "NoMotion", type: .Hidden)
    public static let AnimateBounds = PaneMotion(name: "AnimateBounds", type: .Shown)
    public static let EnterFromLeft = PaneMotion(name: "EnterFromLeft", type: .Entering)
    public static let EnterFromRight = PaneMotion(name: "EnterFromRight", type: .Entering)
    public static let EnterFromLeftDelayed = PaneMotion(name: "EnterFromLeftDelayed", type: .Entering)
    public static let EnterFromRightDelayed = PaneMotion(name: "EnterFromRightDelayed", type: .Entering)
    public static let ExitToLeft = PaneMotion(name: "ExitToLeft", type: .Exiting)
    public static let ExitToRight = PaneMotion(name: "ExitToRight", type: .Exiting)
    public static let EnterWithExpand = PaneMotion(name: "EnterWithExpand", type: .Entering)
    public static let ExitWithShrink = PaneMotion(name: "ExitWithShrink", type: .Exiting)
    public static let EnterAsModal = PaneMotion(name: "EnterAsModal", type: .EnteringModal)
    public static let ExitAsModal = PaneMotion(name: "ExitAsModal", type: .ExitingModal)
}

func calculatePaneMotion<Value: PaneScaffoldValue, Order: PaneScaffoldHorizontalOrder>(
    _ previousScaffoldValue: Value, _ currentScaffoldValue: Value, _ paneOrder: Order
) -> [PaneMotion] where Value.Role == Order.Role {
    let numOfPanes = paneOrder.size
    var types = [PaneMotion.Kind](repeating: .Hidden, count: numOfPanes)
    var motions = [PaneMotion](repeating: .NoMotion, count: numOfPanes)
    var firstShown = numOfPanes, firstEntering = numOfPanes
    var lastShown = -1, lastEntering = -1
    // Who keeps showing and who enters; the ones that keep showing animate their bounds.
    paneOrder.forEachIndexed { i, role in
        types[i] = .calculate(previousScaffoldValue[role], currentScaffoldValue[role])
        if types[i] == .Shown {
            firstShown = min(firstShown, i); lastShown = max(lastShown, i); motions[i] = .AnimateBounds
        } else if types[i] == .Entering {
            firstEntering = min(firstEntering, i); lastEntering = max(lastEntering, i)
        }
    }
    // Exiting panes.
    var hasPanesExitToRight = false, hasPanesExitToLeft = false
    var firstExitToRight = numOfPanes, lastExitToLeft = -1
    for i in 0..<numOfPanes where types[i] == .Exiting {
        let shownLeft = firstShown < i, enteringLeft = firstEntering < i
        let shownRight = lastShown > i, enteringRight = lastEntering > i
        func right() { hasPanesExitToRight = true; firstExitToRight = min(firstExitToRight, i); motions[i] = .ExitToRight }
        func left() { hasPanesExitToLeft = true; lastExitToLeft = max(lastExitToLeft, i); motions[i] = .ExitToLeft }
        if !shownRight && !enteringRight { right() }
        else if !shownLeft && !enteringLeft { left() }
        else if !shownRight { right() }
        else if !shownLeft { left() }
        else { motions[i] = .ExitWithShrink }
    }
    // Entering panes.
    for i in 0..<numOfPanes where types[i] == .Entering {
        let noBlockingRight = !(lastShown > i) && !(lastExitToLeft > i)
        let noBlockingLeft = !(firstShown < i) && !(firstExitToRight < i)
        if noBlockingRight && !hasPanesExitToRight { motions[i] = .EnterFromRight }
        else if noBlockingLeft && !hasPanesExitToLeft { motions[i] = .EnterFromLeft }
        else if noBlockingRight { motions[i] = .EnterFromRightDelayed }
        else if noBlockingLeft { motions[i] = .EnterFromLeftDelayed }
        else { motions[i] = .EnterWithExpand }
    }
    // Levitated panes.
    for i in 0..<numOfPanes {
        if types[i] == .EnteringModal { motions[i] = .EnterAsModal }
        else if types[i] == .ExitingModal { motions[i] = .ExitAsModal }
    }
    return motions
}
#endif
