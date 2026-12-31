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
// Modified for SwiftMultiplatform: translated to Swift. This file is the logic, on every platform: the types, the rule that
// picks one, the showing and hiding, and the layout. The looks are NavigationSuiteMaterial.swift (Android and Linux) and
// cupertino/NavigationSuiteCupertino.swift (Apple). The deprecated overloads are left out.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

public struct NavigationSuiteType: Equatable, Hashable, CustomStringConvertible {
    public let description: String
    public static let ShortNavigationBarCompact = NavigationSuiteType(description: "ShortNavigationBarCompact")
    public static let ShortNavigationBarMedium = NavigationSuiteType(description: "ShortNavigationBarMedium")
    public static let WideNavigationRailCollapsed = NavigationSuiteType(description: "WideNavigationRailCollapsed")
    public static let WideNavigationRailExpanded = NavigationSuiteType(description: "WideNavigationRailExpanded")
    public static let NavigationBar = NavigationSuiteType(description: "NavigationBar")
    public static let NavigationRail = NavigationSuiteType(description: "NavigationRail")
    public static let NavigationDrawer = NavigationSuiteType(description: "NavigationDrawer")
    public static let None = NavigationSuiteType(description: "None")

    package var isNavigationBar: Bool { self == .ShortNavigationBarCompact || self == .ShortNavigationBarMedium || self == .NavigationBar }
}

public enum NavigationSuiteScaffoldDefaults {
    public static func navigationSuiteType(_ adaptiveInfo: WindowAdaptiveInfo) -> NavigationSuiteType {
        if adaptiveInfo.windowSizeClass.minWidth == DpWidthSizeClasses.Compact { return .ShortNavigationBarCompact }
        if adaptiveInfo.windowPosture.isTabletop || adaptiveInfo.windowSizeClass.minHeight == DpHeightSizeClasses.Compact {
            return .ShortNavigationBarMedium
        }
        return .WideNavigationRailCollapsed
    }

    public static func calculateFromAdaptiveInfo(_ adaptiveInfo: WindowAdaptiveInfo) -> NavigationSuiteType {
        if adaptiveInfo.windowPosture.isTabletop || adaptiveInfo.windowSizeClass.minHeight == DpHeightSizeClasses.Compact
            || adaptiveInfo.windowSizeClass.minWidth == DpWidthSizeClasses.Compact {
            return .NavigationBar
        }
        return .NavigationRail
    }

    public static let primaryActionContentAlignment = HAlign.end
}

public enum NavigationSuiteScaffoldValue: String {
    case visible = "Visible", hidden = "Hidden"
    public static let Visible = NavigationSuiteScaffoldValue.visible, Hidden = NavigationSuiteScaffoldValue.hidden
}

private let suiteSpring = AnimationSpec.spring(dampingRatio: 0.9, stiffness: 700)

/// Shows and hides the navigation component.
public final class NavigationSuiteScaffoldState {
    private let internalState: Animatable<Float>
    init(_ initialValue: NavigationSuiteScaffoldValue) { internalState = Animatable(initialValue == .Visible ? 1 : 0, converter: .float) }

    public var isAnimating: Bool { internalState.isRunning }
    public var targetValue: NavigationSuiteScaffoldValue { internalState.targetValue == 1 ? .Visible : .Hidden }
    public var currentValue: NavigationSuiteScaffoldValue { shown.value }
    private lazy var shown = derivedStateOf { [unowned self] () -> NavigationSuiteScaffoldValue in internalState.value == 1 ? .Visible : .Hidden }

    @MainActor public func hide() async { _ = await internalState.animateTo(0, animationSpec: suiteSpring) }
    @MainActor public func show() async { _ = await internalState.animateTo(1, animationSpec: suiteSpring) }
    @MainActor public func toggle() async { _ = await internalState.animateTo(targetValue == .Visible ? 0 : 1, animationSpec: suiteSpring) }
    @MainActor public func snapTo(_ targetValue: NavigationSuiteScaffoldValue) async { internalState.snapTo(targetValue == .Visible ? 1 : 0) }
}

public func rememberNavigationSuiteScaffoldState(initialValue: NavigationSuiteScaffoldValue = .Visible,
                                                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> NavigationSuiteScaffoldState {
    rememberSaveable(saver: Saver<NavigationSuiteScaffoldState, String>(
        save: { $0.targetValue.rawValue },
        restore: { NavigationSuiteScaffoldValue(rawValue: $0).map { NavigationSuiteScaffoldState($0) } }),
        file: file, line: line, column: column) { NavigationSuiteScaffoldState(initialValue) }
}

public func NavigationSuiteScaffoldLayout(
    navigationSuite: @escaping () -> Void,
    navigationSuiteType: NavigationSuiteType,
    state: NavigationSuiteScaffoldState? = nil,
    primaryActionContent: @escaping () -> Void = {},
    primaryActionContentHorizontalAlignment: HAlign = NavigationSuiteScaffoldDefaults.primaryActionContentAlignment,
    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
    content: @escaping () -> Void
) {
    suiteLayout(navigationSuite: navigationSuite, navigationSuiteType: navigationSuiteType, state: state, barOverContent: false,
                primaryActionContent: primaryActionContent, primaryActionContentHorizontalAlignment: primaryActionContentHorizontalAlignment,
                file: file, line: line, column: column, content: content)
}

/// `barOverContent`: a bar floats over the content, which keeps the whole height and scrolls under it.
package func suiteLayout(
    navigationSuite: @escaping () -> Void,
    navigationSuiteType: NavigationSuiteType,
    state: NavigationSuiteScaffoldState?,
    barOverContent: Bool,
    primaryActionContent: @escaping () -> Void,
    primaryActionContentHorizontalAlignment: HAlign,
    file: StaticString, line: UInt, column: UInt,
    content: @escaping () -> Void
) {
    let own = rememberNavigationSuiteScaffoldState(file: file, line: line, column: column), state = state ?? own
    // Read while measuring: hiding and showing don't recompose.
    let progress = animateFloatState(state.currentValue == .Hidden ? 0 : 1, animationSpec: suiteSpring,
                                     file: file, line: line, column: column)
    Layout(.empty, file: file, line: line, column: column, content: {
        // Each in a Box, so the Surface's minimum constraints stay with the Box.
        Box(Modifier.empty.layoutId("navigationSuite")) { navigationSuite() }
        Box(Modifier.empty.layoutId("primaryActionContent")) { primaryActionContent() }
        Box(Modifier.empty.layoutId("content")) { content() }
    }) { (scope: MeasureScope, measurables: [Measurable], constraints: Constraints) -> MeasureResult in
        func part(_ id: String) -> Measurable { measurables.first { $0.layoutId == AnyHashable(id) }! }
        let animationProgress = CGFloat(progress.value)
        let loose = Constraints(minW: 0, maxW: constraints.maxWidth, minH: 0, maxH: constraints.maxHeight)
        let navigation = part("navigationSuite").measure(loose)
        let action = part("primaryActionContent").measure(loose)
        let isBar = navigationSuiteType.isNavigationBar
        let height = constraints.maxHeight, width = constraints.maxWidth
        // Whole pixels, cut off towards zero as `toInt()` does.
        func cut(_ v: CGFloat) -> CGFloat { (v * scope.density).rounded(.towardZero) / scope.density }
        let shownHeight = cut(navigation.height * animationProgress), shownWidth = cut(navigation.width * animationProgress)
        let contentHeight = barOverContent ? height : max(0, height - shownHeight), contentWidth = max(0, width - shownWidth)
        let body = part("content").measure(isBar
            ? Constraints(minW: constraints.minWidth, maxW: constraints.maxWidth, minH: contentHeight, maxH: contentHeight)
            : Constraints(minW: contentWidth, maxW: contentWidth, minH: constraints.minHeight, maxH: constraints.maxHeight))
        return scope.layout(width, height) { p in
            if isBar {
                body.placeRelative(x: 0, y: 0)
                navigation.placeRelative(x: 0, y: height - shownHeight)
                let padding = PixelGrid.round(16)
                #if canImport(UIKit)
                let centered = PixelGrid.round((width - action.width) / 2)
                #else
                let centered = PixelGrid.halved(width - action.width)
                #endif
                let x = primaryActionContentHorizontalAlignment == .start ? padding
                    : primaryActionContentHorizontalAlignment == .center ? centered
                    : width - action.width - padding
                action.placeRelative(x: x, y: height - action.height - padding - shownHeight)
            } else {
                navigation.placeRelative(x: cut(-navigation.width * (1 - animationProgress)), y: 0)
                body.placeRelative(x: shownWidth, y: 0)
            }
        }
    }
}

public func NavigationSuiteScaffoldLayout(
    navigationSuite: @escaping () -> Void,
    layoutType: NavigationSuiteType? = nil,
    state: NavigationSuiteScaffoldState? = nil,
    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
    content: @escaping () -> Void = {}
) {
    NavigationSuiteScaffoldLayout(navigationSuite: navigationSuite,
                                  navigationSuiteType: layoutType ?? NavigationSuiteScaffoldDefaults.calculateFromAdaptiveInfo(currentWindowAdaptiveInfo()),
                                  state: state, file: file, line: line, column: column, content: content)
}
#endif
