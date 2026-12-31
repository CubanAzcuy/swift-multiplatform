/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. The elevation is the type all components share here.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// The floating action button's heights: the same four as every component's (Kotlin's own class holds only those).
public typealias FloatingActionButtonElevation = ComponentElevation

/// The screen's main action, floating over it.
public func FloatingActionButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, shape: Shape? = nil, containerColor: Color? = nil, contentColor: Color? = nil,
        elevation: ComponentElevation? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, shape as Any, containerColor as Any, contentColor as Any, elevation as Any, interactionSource as Any, SameClosure(f: content)]) {
        fab(onClick, LocalMaterialTypography.current.labelLarge, FabBaselineTokens.containerWidth, FabBaselineTokens.containerHeight, modifier, shape ?? FloatingActionButtonDefaults.shape, containerColor, contentColor, elevation,
            interactionSource, file, line, column, content)
    }
}

public func SmallFloatingActionButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, shape: Shape? = nil, containerColor: Color? = nil, contentColor: Color? = nil,
        elevation: ComponentElevation? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, shape as Any, containerColor as Any, contentColor as Any, elevation as Any, interactionSource as Any, SameClosure(f: content)]) {
        FloatingActionButton(onClick: onClick, modifier: modifier.sizeIn(minWidth: FabSmallTokens.containerWidth, minHeight: FabSmallTokens.containerHeight), shape: shape ?? FloatingActionButtonDefaults.smallShape, containerColor: containerColor,
                             contentColor: contentColor, elevation: elevation, interactionSource: interactionSource, file: file, line: line, column: column, content: content)
    }
}

public func MediumFloatingActionButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, shape: Shape? = nil, containerColor: Color? = nil, contentColor: Color? = nil,
        elevation: ComponentElevation? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, shape as Any, containerColor as Any, contentColor as Any, elevation as Any, interactionSource as Any, SameClosure(f: content)]) {
        FloatingActionButton(onClick: onClick, modifier: modifier.sizeIn(minWidth: FabMediumTokens.containerWidth, minHeight: FabMediumTokens.containerHeight), shape: shape ?? FloatingActionButtonDefaults.mediumShape, containerColor: containerColor,
                             contentColor: contentColor, elevation: elevation, interactionSource: interactionSource, file: file, line: line, column: column, content: content)
    }
}

public func LargeFloatingActionButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, shape: Shape? = nil, containerColor: Color? = nil, contentColor: Color? = nil,
        elevation: ComponentElevation? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, shape as Any, containerColor as Any, contentColor as Any, elevation as Any, interactionSource as Any, SameClosure(f: content)]) {
        FloatingActionButton(onClick: onClick, modifier: modifier.sizeIn(minWidth: FabLargeTokens.containerWidth, minHeight: FabLargeTokens.containerHeight), shape: shape ?? FloatingActionButtonDefaults.largeShape, containerColor: containerColor,
                             contentColor: contentColor, elevation: elevation, interactionSource: interactionSource, file: file, line: line, column: column, content: content)
    }
}

private func fab(_ onClick: @escaping () -> Void, _ style: TextStyle, _ minWidth: CGFloat?, _ minHeight: CGFloat?, _ modifier: Modifier, _ shape: Shape, _ container: Color?, _ content: Color?,
                 _ elevation: ComponentElevation?, _ given: MutableInteractionSource?, _ file: StaticString, _ line: UInt, _ column: UInt, _ body: @escaping () -> Void) {
    let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = given ?? own, e = elevation ?? FloatingActionButtonDefaults.elevation()
    let color = container ?? FloatingActionButtonDefaults.containerColor, ink = content ?? contentColorFor(color)
    clickableSurface(onClick, modifier, true, .button, shape, color, ink, e.defaultElevation, e.shadowElevation(enabled: true, source, file: file, line: line, column: column), nil, source, file, line, column) {
        ProvideTextStyle(style) {
            Box(minWidth == nil && minHeight == nil ? .empty : Modifier.empty.defaultMinSize(minWidth: minWidth, minHeight: minHeight), contentAlignment: .center, content: body)
        }
    }
}

/// Small, with text: `content` is laid out in a row.
public func SmallExtendedFloatingActionButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, shape: Shape? = nil, containerColor: Color? = nil, contentColor: Color? = nil,
        elevation: ComponentElevation? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, shape as Any, containerColor as Any, contentColor as Any, elevation as Any, interactionSource as Any, SameClosure(f: content)]) {
        fab(onClick, LocalMaterialTypography.current.titleMedium, nil, nil, modifier, shape ?? FloatingActionButtonDefaults.smallExtendedFabShape, containerColor, contentColor, elevation, interactionSource, file, line, column) {
            Row(Modifier.empty.sizeIn(minWidth: ExtendedFabSmallTokens.containerHeight, minHeight: ExtendedFabSmallTokens.containerHeight).paddingRelative(EdgeInsets(left: ExtendedFabSmallTokens.leadingSpace, right: ExtendedFabSmallTokens.trailingSpace)),
                horizontalArrangement: .center, verticalAlignment: .center, content: content)
        }
    }
}

/// Small, with text that slides away when it is not `expanded`.
public func SmallExtendedFloatingActionButton(text: @escaping () -> Void, icon: @escaping () -> Void, onClick: @escaping () -> Void, modifier: Modifier = .empty, expanded: Bool = true, shape: Shape? = nil,
        containerColor: Color? = nil, contentColor: Color? = nil,
        elevation: ComponentElevation? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameClosure(f: text), SameClosure(f: icon), SameClosure(f: onClick), modifier, expanded, shape as Any, containerColor as Any, contentColor as Any, elevation as Any, interactionSource as Any]) {
        fab(onClick, LocalMaterialTypography.current.titleMedium, nil, nil, modifier, shape ?? FloatingActionButtonDefaults.smallExtendedFabShape, containerColor, contentColor, elevation, interactionSource, file, line, column) {
            extended(text, icon, expanded, least: ExtendedFabSmallTokens.containerHeight, start: ExtendedFabSmallTokens.leadingSpace, end: ExtendedFabSmallTokens.trailingSpace, gap: ExtendedFabSmallTokens.iconLabelSpace)
        }
    }
}

/// Medium, with text: `content` is laid out in a row.
public func MediumExtendedFloatingActionButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, shape: Shape? = nil, containerColor: Color? = nil, contentColor: Color? = nil,
        elevation: ComponentElevation? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, shape as Any, containerColor as Any, contentColor as Any, elevation as Any, interactionSource as Any, SameClosure(f: content)]) {
        fab(onClick, LocalMaterialTypography.current.titleLarge, nil, nil, modifier, shape ?? FloatingActionButtonDefaults.mediumExtendedFabShape, containerColor, contentColor, elevation, interactionSource, file, line, column) {
            Row(Modifier.empty.sizeIn(minWidth: ExtendedFabMediumTokens.containerHeight, minHeight: ExtendedFabMediumTokens.containerHeight).paddingRelative(EdgeInsets(left: ExtendedFabMediumTokens.leadingSpace, right: ExtendedFabMediumTokens.trailingSpace)),
                horizontalArrangement: .center, verticalAlignment: .center, content: content)
        }
    }
}

/// Medium, with text that slides away when it is not `expanded`.
public func MediumExtendedFloatingActionButton(text: @escaping () -> Void, icon: @escaping () -> Void, onClick: @escaping () -> Void, modifier: Modifier = .empty, expanded: Bool = true, shape: Shape? = nil,
        containerColor: Color? = nil, contentColor: Color? = nil,
        elevation: ComponentElevation? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameClosure(f: text), SameClosure(f: icon), SameClosure(f: onClick), modifier, expanded, shape as Any, containerColor as Any, contentColor as Any, elevation as Any, interactionSource as Any]) {
        fab(onClick, LocalMaterialTypography.current.titleLarge, nil, nil, modifier, shape ?? FloatingActionButtonDefaults.mediumExtendedFabShape, containerColor, contentColor, elevation, interactionSource, file, line, column) {
            extended(text, icon, expanded, least: ExtendedFabMediumTokens.containerHeight, start: ExtendedFabMediumTokens.leadingSpace, end: ExtendedFabMediumTokens.trailingSpace, gap: 12)
        }
    }
}

/// Large, with text: `content` is laid out in a row.
public func LargeExtendedFloatingActionButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, shape: Shape? = nil, containerColor: Color? = nil, contentColor: Color? = nil,
        elevation: ComponentElevation? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, shape as Any, containerColor as Any, contentColor as Any, elevation as Any, interactionSource as Any, SameClosure(f: content)]) {
        fab(onClick, LocalMaterialTypography.current.headlineSmall, nil, nil, modifier, shape ?? FloatingActionButtonDefaults.largeExtendedFabShape, containerColor, contentColor, elevation, interactionSource, file, line, column) {
            Row(Modifier.empty.sizeIn(minWidth: ExtendedFabLargeTokens.containerHeight, minHeight: ExtendedFabLargeTokens.containerHeight).paddingRelative(EdgeInsets(left: ExtendedFabLargeTokens.leadingSpace, right: ExtendedFabLargeTokens.trailingSpace)),
                horizontalArrangement: .center, verticalAlignment: .center, content: content)
        }
    }
}

/// Large, with text that slides away when it is not `expanded`.
public func LargeExtendedFloatingActionButton(text: @escaping () -> Void, icon: @escaping () -> Void, onClick: @escaping () -> Void, modifier: Modifier = .empty, expanded: Bool = true, shape: Shape? = nil,
        containerColor: Color? = nil, contentColor: Color? = nil,
        elevation: ComponentElevation? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameClosure(f: text), SameClosure(f: icon), SameClosure(f: onClick), modifier, expanded, shape as Any, containerColor as Any, contentColor as Any, elevation as Any, interactionSource as Any]) {
        fab(onClick, LocalMaterialTypography.current.headlineSmall, nil, nil, modifier, shape ?? FloatingActionButtonDefaults.largeExtendedFabShape, containerColor, contentColor, elevation, interactionSource, file, line, column) {
            extended(text, icon, expanded, least: ExtendedFabLargeTokens.containerHeight, start: ExtendedFabLargeTokens.leadingSpace, end: ExtendedFabLargeTokens.trailingSpace, gap: 16)
        }
    }
}

public func ExtendedFloatingActionButton(onClick: @escaping () -> Void, modifier: Modifier = .empty, shape: Shape? = nil, containerColor: Color? = nil, contentColor: Color? = nil,
        elevation: ComponentElevation? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onClick), modifier, shape as Any, containerColor as Any, contentColor as Any, elevation as Any, interactionSource as Any, SameClosure(f: content)]) {
        FloatingActionButton(onClick: onClick, modifier: modifier, shape: shape ?? FloatingActionButtonDefaults.extendedFabShape, containerColor: containerColor, contentColor: contentColor, elevation: elevation,
                             interactionSource: interactionSource, file: file, line: line, column: column) {
            Row(Modifier.empty.sizeIn(minWidth: 80).padding(EdgeInsets(horizontal: 20)), horizontalArrangement: .center, verticalAlignment: .center, content: content)
        }
    }
}

/// A button with an icon and text; without `expanded` only the icon is left.
public func ExtendedFloatingActionButton(text: @escaping () -> Void, icon: @escaping () -> Void, onClick: @escaping () -> Void, modifier: Modifier = .empty, expanded: Bool = true, shape: Shape? = nil,
        containerColor: Color? = nil, contentColor: Color? = nil,
        elevation: ComponentElevation? = nil, interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameClosure(f: text), SameClosure(f: icon), SameClosure(f: onClick), modifier, expanded, shape as Any, containerColor as Any, contentColor as Any, elevation as Any, interactionSource as Any]) {
        FloatingActionButton(onClick: onClick, modifier: modifier, shape: shape ?? FloatingActionButtonDefaults.extendedFabShape, containerColor: containerColor, contentColor: contentColor, elevation: elevation,
                             interactionSource: interactionSource, file: file, line: line, column: column) {
            Row(Modifier.empty.sizeIn(minWidth: expanded ? 80 : FabBaselineTokens.containerWidth).paddingRelative(EdgeInsets(left: expanded ? 16 : 0, right: expanded ? 20 : 0)),
                horizontalArrangement: expanded ? .start : .center, verticalAlignment: .center) {
                icon()
                AnimatedVisibility(expanded, enter: fadeIn(animationSpec: MotionSchemeKeyTokens.defaultEffects) + expandHorizontally(animationSpec: MotionSchemeKeyTokens.fastSpatial, expandFrom: .start),
                                   exit: fadeOut(animationSpec: MotionSchemeKeyTokens.fastEffects) + shrinkHorizontally(animationSpec: MotionSchemeKeyTokens.defaultSpatial, shrinkTowards: .start)) { _ in
                    Row(Modifier.empty.clearAndSetSemantics { _ in }) { Spacer(Modifier.empty.width(12)); text() }
                }
            }
        }
    }
}

private func extended(_ text: @escaping () -> Void, _ icon: @escaping () -> Void, _ expanded: Bool, least: CGFloat, start: CGFloat, end: CGFloat, gap: CGFloat) {
    let t = updateTransition(expanded ? Float(1) : 0, label: "expanded state"), size = MotionSchemeKeyTokens.fastSpatial, opacity = MotionSchemeKeyTokens.fastEffects
    let width = t.animateFloat(transitionSpec: { _ in size }) { $0 }, alpha = t.animateFloat(transitionSpec: { _ in opacity }) { $0 }
    Row(Modifier.empty.layout { measurable, constraints in
            let full = measurable.maxIntrinsicWidth(constraints.maxH), px = PixelGrid.scale
            let w = ((least + (full - least) * CGFloat(width.value)) * px).rounded() / px, p = measurable.measure(constraints)
            return layout(w, p.height) { _ in p.place(x: 0, y: 0) }
        }.sizeIn(minWidth: least, minHeight: least).paddingRelative(EdgeInsets(left: start, right: end)), verticalAlignment: .center) {
        icon()
        let collapsed = remember(ObjectIdentifier(t)) { derivedStateOf { t.currentState == 0 && !t.isRunning } }
        if !collapsed.value {
            Row(Modifier.empty.clearAndSetSemantics { _ in }.graphicsLayer { $0.alpha = CGFloat(alpha.value) }) { Spacer(Modifier.empty.width(gap)); text() }
        }
    }
}

public enum FloatingActionButtonDefaults {
    public static let MediumIconSize = FabMediumTokens.iconSize, LargeIconSize: CGFloat = 36
    public static let ShowHideTargetScale: Float = 0.2
    public static var shape: Shape { FabBaselineTokens.containerShape(LocalMaterialShapes.current) }
    public static var smallShape: Shape { FabSmallTokens.containerShape(LocalMaterialShapes.current) }
    public static var mediumShape: Shape { .rounded(20) }
    public static var largeShape: Shape { FabLargeTokens.containerShape(LocalMaterialShapes.current) }
    public static var extendedFabShape: Shape { ExtendedFabPrimaryTokens.containerShape(LocalMaterialShapes.current) }
    public static var smallExtendedFabShape: Shape { ExtendedFabSmallTokens.containerShape(LocalMaterialShapes.current) }
    public static var mediumExtendedFabShape: Shape { .rounded(20) }
    public static var largeExtendedFabShape: Shape { ExtendedFabLargeTokens.containerShape(LocalMaterialShapes.current) }
    public static var containerColor: Color { FabPrimaryContainerTokens.containerColor(LocalMaterialColorScheme.current) }

    public static func elevation(defaultElevation: CGFloat? = nil, pressedElevation: CGFloat? = nil, focusedElevation: CGFloat? = nil, hoveredElevation: CGFloat? = nil) -> ComponentElevation {
        ComponentElevation(defaultElevation: defaultElevation ?? FabPrimaryContainerTokens.containerElevation, pressedElevation: pressedElevation ?? FabPrimaryContainerTokens.pressedContainerElevation,
                           focusedElevation: focusedElevation ?? FabPrimaryContainerTokens.focusedContainerElevation, hoveredElevation: hoveredElevation ?? FabPrimaryContainerTokens.hoveredContainerElevation,
                           draggedElevation: defaultElevation ?? FabPrimaryContainerTokens.containerElevation)   // a drag doesn't move a button's shadow
    }
    public static func loweredElevation(defaultElevation: CGFloat? = nil, pressedElevation: CGFloat? = nil, focusedElevation: CGFloat? = nil, hoveredElevation: CGFloat? = nil) -> ComponentElevation {
        elevation(defaultElevation: defaultElevation ?? ElevationTokens.level1, pressedElevation: pressedElevation ?? ElevationTokens.level1,
                  focusedElevation: focusedElevation ?? ElevationTokens.level1, hoveredElevation: hoveredElevation ?? ElevationTokens.level2)
    }
    public static func bottomAppBarFabElevation(defaultElevation: CGFloat = 0, pressedElevation: CGFloat = 0, focusedElevation: CGFloat = 0, hoveredElevation: CGFloat = 0) -> ComponentElevation {
        elevation(defaultElevation: defaultElevation, pressedElevation: pressedElevation, focusedElevation: focusedElevation, hoveredElevation: hoveredElevation)
    }
}

public extension Modifier {
    /// Shows and hides a floating button: it shrinks towards `alignment` and fades. Hidden, it takes no room.
    __consuming func animateFloatingActionButton(visible: Bool, alignment: Alignment, targetScale: Float = FloatingActionButtonDefaults.ShowHideTargetScale, scaleAnimationSpec: AnimationSpec? = nil, alphaAnimationSpec: AnimationSpec? = nil,
                                     file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        let size = animateFloatState(visible ? 1 : 0, animationSpec: scaleAnimationSpec ?? MotionSchemeKeyTokens.fastSpatial, file: file, line: line, column: column)
        let alpha = animateFloatState(visible ? 1 : 0, animationSpec: alphaAnimationSpec ?? MotionSchemeKeyTokens.fastEffects, file: file, line: line, column: column &+ 1)
        let gone = remember(file: file, line: line, column: column &+ 2) { derivedStateOf { alpha.value == 0 } }
        let at = alignment.align(.zero, CGSize(width: 1, height: 1), LocalLayoutDirection.current)
        return self.layout(file: file, line: line, column: column) { measurable, constraints in
            if gone.value { return SwiftMultiplatform.layout(0, 0) { _ in } }
            let p = measurable.measure(constraints)
            return SwiftMultiplatform.layout(p.width, p.height) { _ in p.place(x: 0, y: 0) }
        }.graphicsLayer(file: file, line: line, column: column) { g in
            let s = CGFloat(targetScale + (1 - targetScale) * size.value)
            g.alpha = CGFloat(alpha.value); g.scaleX = s; g.scaleY = s; g.transformOrigin = TransformOrigin(at.x, at.y)
        }
    }
}
#endif
