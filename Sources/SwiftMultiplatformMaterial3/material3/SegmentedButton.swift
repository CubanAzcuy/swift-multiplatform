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
// Modified for SwiftMultiplatform: translated to Swift. The row scopes are classes, the check icon is in this file, hidden overloads are left out.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// Receiver of a `MultiChoiceSegmentedButtonRow`.
public final class MultiChoiceSegmentedButtonRowScope {
    init() {}
    /// A button that can be on or off on its own.
    public func SegmentedButton(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, shape: Shape, modifier: Modifier = .empty,
                                enabled: Bool = true, colors: SegmentedButtonColors? = nil, border: BorderStroke? = nil,
                                contentPadding: EdgeInsets = SegmentedButtonDefaults.ContentPadding,
                                interactionSource: MutableInteractionSource? = nil, icon: (() -> Void)? = nil,
                                file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, label: @escaping () -> Void) {
        restartable(siteKey(file, line, column), [self, checked, SameFunction(onCheckedChange), shape, modifier, enabled, colors as Any, border as Any, contentPadding, interactionSource as Any, SameClosure(f: icon), SameClosure(f: label)]) {
            let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }
            segmentedButton(checked, shape, modifier, enabled, colors, border, contentPadding, interactionSource ?? own, icon,
                            file, line, column, label) { m, source, indication in
                m.toggleable(value: checked, interactionSource: source, indication: indication, enabled: enabled,
                             file: file, line: line, column: column, onValueChange: onCheckedChange)
            }
        }
    }
}

/// Receiver of a `SingleChoiceSegmentedButtonRow`.
public final class SingleChoiceSegmentedButtonRowScope {
    init() {}
    /// One of a row of which exactly one is chosen.
    public func SegmentedButton(selected: Bool, onClick: @escaping () -> Void, shape: Shape, modifier: Modifier = .empty,
                                enabled: Bool = true, colors: SegmentedButtonColors? = nil, border: BorderStroke? = nil,
                                contentPadding: EdgeInsets = SegmentedButtonDefaults.ContentPadding,
                                interactionSource: MutableInteractionSource? = nil, icon: (() -> Void)? = nil,
                                file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, label: @escaping () -> Void) {
        restartable(siteKey(file, line, column), [self, selected, SameClosure(f: onClick), shape, modifier, enabled, colors as Any, border as Any, contentPadding, interactionSource as Any, SameClosure(f: icon), SameClosure(f: label)]) {
            let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }
            segmentedButton(selected, shape, modifier, enabled, colors, border, contentPadding, interactionSource ?? own, icon,
                            file, line, column, label) { m, source, indication in
                m.selectable(selected: selected, interactionSource: source, indication: indication, enabled: enabled,
                             role: .radioButton, file: file, line: line, column: column, onClick: onClick)
            }
        }
    }
}

private let checkedZIndexFactor: CGFloat = 5
private let iconSpacing: CGFloat = 8

private func segmentedButton(_ active: Bool, _ shape: Shape, _ modifier: Modifier, _ enabled: Bool, _ colors: SegmentedButtonColors?,
                             _ border: BorderStroke?, _ contentPadding: EdgeInsets, _ source: MutableInteractionSource,
                             _ icon: (() -> Void)?, _ file: StaticString, _ line: UInt, _ column: UInt,
                             _ label: @escaping () -> Void, _ input: @escaping (Modifier, MutableInteractionSource, any Indication) -> Modifier) {
    let colors = colors ?? SegmentedButtonDefaults.colors()
    let border = border ?? SegmentedButtonDefaults.borderStroke(colors.borderColor(enabled, active))
    let containerColor = colors.containerColor(enabled, active)
    let contentColor = colors.contentColor(enabled, active)
    // The pressed, focused or chosen button is drawn over its neighbours' borders.
    let interactions = (source.collectIsPressedAsState().value ? 1 : 0) + (source.collectIsFocusedAsState().value ? 1 : 0)
    let z = CGFloat(interactions) + (active ? checkedZIndexFactor : 0)
    let m = modifier.weight(1).zIndex(z)
        .defaultMinSize(minWidth: ButtonDefaults.MinWidth, minHeight: ButtonDefaults.MinHeight)
        .minimumInteractiveComponentSize(file: file, line: line, column: column)
    interactiveSurface(m, shape, containerColor, contentColor, 0, 0, border, {
        input($0.childSemantics(file: file, line: line, column: column), source, ripple(color: LocalRippleConfiguration.current?.color ?? contentColor, focusRingShape: shape))
    }, file, line, column) {
        segmentedButtonContent(icon ?? { SegmentedButtonDefaults.Icon(active: active) }, label, contentPadding)
    }
}

/// Buttons side by side of which one is chosen.
public func SingleChoiceSegmentedButtonRow(_ modifier: Modifier = .empty, space: CGFloat = SegmentedButtonDefaults.BorderWidth,
                                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                           content: @escaping (SingleChoiceSegmentedButtonRowScope) -> Void) {
    restartable(siteKey(file, line, column), [modifier, space, SameFunction(content)]) {
        Row(modifier.selectableGroup().defaultMinSize(minHeight: OutlinedSegmentedButtonTokens.containerHeight).width(.min),
            horizontalArrangement: .spacedBy(-space), verticalAlignment: .center, file: file, line: line, column: column) {
            content(remember(file: file, line: line, column: column) { SingleChoiceSegmentedButtonRowScope() })
        }
    }
}

/// Buttons side by side, each on or off.
public func MultiChoiceSegmentedButtonRow(_ modifier: Modifier = .empty, space: CGFloat = SegmentedButtonDefaults.BorderWidth,
                                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                          content: @escaping (MultiChoiceSegmentedButtonRowScope) -> Void) {
    restartable(siteKey(file, line, column), [modifier, space, SameFunction(content)]) {
        Row(modifier.defaultMinSize(minHeight: OutlinedSegmentedButtonTokens.containerHeight).width(.min),
            horizontalArrangement: .spacedBy(-space), verticalAlignment: .center, file: file, line: line, column: column) {
            content(remember(file: file, line: line, column: column) { MultiChoiceSegmentedButtonRowScope() })
        }
    }
}

/// The label moves over by half an icon when the icon comes or goes.
private final class SegmentedButtonContentState {
    var animatable: Animatable<CGFloat>?
    var initialOffset: CGFloat?
}

private func segmentedButtonContent(_ icon: @escaping () -> Void, _ content: @escaping () -> Void, _ contentPadding: EdgeInsets) {
    Box(Modifier.empty.paddingRelative(contentPadding), contentAlignment: .center) {
        ProvideTextStyle(OutlinedSegmentedButtonTokens.labelTextFont(LocalMaterialTypography.current)) {
            let scope = rememberCoroutineScope(), spec = MotionSchemeKeyTokens.fastSpatial
            let state = remember { SegmentedButtonContentState() }
            Layout(Modifier.empty.height(.min), contents: [icon, content]) { _, measurables, constraints in
                let iconPlaceables = measurables[0].map { $0.measure(constraints) }
                let iconWidth = iconPlaceables.map(\.width).max() ?? 0
                let contentPlaceables = measurables[1].map { $0.measure(constraints) }
                let contentWidth = contentPlaceables.map(\.width).max() ?? 0
                let height = contentPlaceables.map(\.height).max() ?? 0
                let iconSize = SegmentedButtonDefaults.IconSize
                let width = max(iconSize, iconWidth) + iconSpacing + contentWidth
                let offsetX = iconWidth == 0 ? -PixelGrid.halved(iconSize + iconSpacing) : 0
                if state.initialOffset == nil {
                    state.initialOffset = offsetX
                } else {
                    let anim = state.animatable ?? Animatable(state.initialOffset!)
                    state.animatable = anim
                    if anim.targetValue != offsetX {
                        scope.launch { _ = await anim.animateTo(offsetX, animationSpec: spec) }
                    }
                }
                return layout(width, height) { _ in
                    for p in iconPlaceables { p.place(x: 0, y: PixelGrid.halved(height - p.height)) }
                    let contentOffsetX = iconSize + iconSpacing + PixelGrid.round(state.animatable?.value ?? offsetX)
                    for p in contentPlaceables { p.place(x: contentOffsetX, y: PixelGrid.halved(height - p.height)) }
                }
            }
        }
    }
}

/// Default values of segmented buttons.
public enum SegmentedButtonDefaults {
    public static func colors(activeContainerColor: Color? = nil, activeContentColor: Color? = nil, activeBorderColor: Color? = nil,
                              inactiveContainerColor: Color? = nil, inactiveContentColor: Color? = nil, inactiveBorderColor: Color? = nil,
                              disabledActiveContainerColor: Color? = nil, disabledActiveContentColor: Color? = nil,
                              disabledActiveBorderColor: Color? = nil, disabledInactiveContainerColor: Color? = nil,
                              disabledInactiveContentColor: Color? = nil, disabledInactiveBorderColor: Color? = nil) -> SegmentedButtonColors {
        // Compose's takeOrElse: an unspecified colour means the default.
        let activeContainerColor = activeContainerColor.specified
        let activeContentColor = activeContentColor.specified
        let activeBorderColor = activeBorderColor.specified
        let inactiveContainerColor = inactiveContainerColor.specified
        let inactiveContentColor = inactiveContentColor.specified
        let inactiveBorderColor = inactiveBorderColor.specified
        let disabledActiveContainerColor = disabledActiveContainerColor.specified
        let disabledActiveContentColor = disabledActiveContentColor.specified
        let disabledActiveBorderColor = disabledActiveBorderColor.specified
        let disabledInactiveContainerColor = disabledInactiveContainerColor.specified
        let disabledInactiveContentColor = disabledInactiveContentColor.specified
        let disabledInactiveBorderColor = disabledInactiveBorderColor.specified
        let s = LocalMaterialColorScheme.current
        typealias T = OutlinedSegmentedButtonTokens
        let disabledText = T.disabledLabelTextColor(s).copy(alpha: T.disabledLabelTextOpacity)
        let disabledOutline = T.outlineColor(s).copy(alpha: T.disabledOutlineOpacity)
        return SegmentedButtonColors(
            activeContainerColor: activeContainerColor ?? T.selectedContainerColor(s),
            activeContentColor: activeContentColor ?? T.selectedLabelTextColor(s),
            activeBorderColor: activeBorderColor ?? T.outlineColor(s),
            inactiveContainerColor: inactiveContainerColor ?? .clear,
            inactiveContentColor: inactiveContentColor ?? T.unselectedLabelTextColor(s),
            inactiveBorderColor: inactiveBorderColor ?? T.outlineColor(s),
            disabledActiveContainerColor: disabledActiveContainerColor ?? T.selectedContainerColor(s),
            disabledActiveContentColor: disabledActiveContentColor ?? disabledText,
            disabledActiveBorderColor: disabledActiveBorderColor ?? disabledOutline,
            disabledInactiveContainerColor: disabledInactiveContainerColor ?? .clear,
            disabledInactiveContentColor: disabledInactiveContentColor ?? disabledText,
            disabledInactiveBorderColor: disabledInactiveBorderColor ?? disabledOutline)
    }

    public static var baseShape: Shape { OutlinedSegmentedButtonTokens.shape(LocalMaterialShapes.current) }

    /// The shape of the button at `index` of `count`: only the row's two ends are round.
    public static func itemShape(index: Int, count: Int, baseShape: Shape? = nil) -> Shape {
        let base = baseShape ?? self.baseShape
        if count == 1 { return base }
        if index == 0 { return base.segmentEnd(start: true) }
        if index == count - 1 { return base.segmentEnd(start: false) }
        return .rectangle
    }

    public static let BorderWidth: CGFloat = 1
    public static let IconSize: CGFloat = 18
    public static let ContentPadding = EdgeInsets(left: 12, top: ButtonDefaults.ContentPadding.top,
                                                     right: 12, bottom: ButtonDefaults.ContentPadding.bottom)

    public static func ActiveIcon(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), []) {
            SwiftMultiplatformMaterial3.Icon(imageVector: segmentedCheck, contentDescription: nil, modifier: Modifier.empty.size(IconSize))
        }
    }

    /// The check that grows in when the button is chosen; with `inactiveContent`, a fade between the two.
    public static func Icon(active: Bool, activeContent: (() -> Void)? = nil, inactiveContent: (() -> Void)? = nil,
                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [active, SameClosure(f: activeContent), SameClosure(f: inactiveContent)]) {
            let activeContent = activeContent ?? { ActiveIcon() }
            if let inactiveContent {
                Crossfade(active, animationSpec: MotionSchemeKeyTokens.defaultEffects, file: file, line: line, column: column) {
                    if $0 { activeContent() } else { inactiveContent() }
                }
            } else {
                AnimatedVisibility(active,
                                   enter: fadeIn(animationSpec: MotionSchemeKeyTokens.defaultEffects)
                                       + scaleIn(animationSpec: MotionSchemeKeyTokens.fastSpatial, initialScale: 0,
                                                 transformOrigin: TransformOrigin(0, 1)),
                                   exit: ExitTransition.None, file: file, line: line, column: column) { _ in activeContent() }
            }
        }
    }

    public static func borderStroke(_ color: Color, width: CGFloat = BorderWidth) -> BorderStroke { BorderStroke(width, color) }
}

private let segmentedCheck = ImageVector.Builder(name: "Filled.Check", defaultWidth: 24, defaultHeight: 24, viewportWidth: 24, viewportHeight: 24)
    .addPath(addPathNodes("M9 16.17L4.83 12l-1.42 1.41L9 19 21 7l-1.41-1.41z"), fill: SolidColor(.black)).build()

private extension Shape {
    /// CornerBasedShape's `start()` / `end()`: the corners of the other side are squared off.
    func segmentEnd(start: Bool) -> Shape {
        start ? copy(topEnd: .Zero, bottomEnd: .Zero) : copy(topStart: .Zero, bottomStart: .Zero)
    }
}

public struct SegmentedButtonColors: Equatable {
    public let activeContainerColor: Color, activeContentColor: Color, activeBorderColor: Color
    public let inactiveContainerColor: Color, inactiveContentColor: Color, inactiveBorderColor: Color
    public let disabledActiveContainerColor: Color, disabledActiveContentColor: Color, disabledActiveBorderColor: Color
    public let disabledInactiveContainerColor: Color, disabledInactiveContentColor: Color, disabledInactiveBorderColor: Color

    public init(activeContainerColor: Color, activeContentColor: Color, activeBorderColor: Color,
                inactiveContainerColor: Color, inactiveContentColor: Color, inactiveBorderColor: Color,
                disabledActiveContainerColor: Color, disabledActiveContentColor: Color, disabledActiveBorderColor: Color,
                disabledInactiveContainerColor: Color, disabledInactiveContentColor: Color, disabledInactiveBorderColor: Color) {
        self.activeContainerColor = activeContainerColor; self.activeContentColor = activeContentColor; self.activeBorderColor = activeBorderColor
        self.inactiveContainerColor = inactiveContainerColor; self.inactiveContentColor = inactiveContentColor; self.inactiveBorderColor = inactiveBorderColor
        self.disabledActiveContainerColor = disabledActiveContainerColor; self.disabledActiveContentColor = disabledActiveContentColor
        self.disabledActiveBorderColor = disabledActiveBorderColor
        self.disabledInactiveContainerColor = disabledInactiveContainerColor; self.disabledInactiveContentColor = disabledInactiveContentColor
        self.disabledInactiveBorderColor = disabledInactiveBorderColor
    }

    func borderColor(_ enabled: Bool, _ active: Bool) -> Color {
        enabled ? (active ? activeBorderColor : inactiveBorderColor) : (active ? disabledActiveBorderColor : disabledInactiveBorderColor)
    }
    func contentColor(_ enabled: Bool, _ active: Bool) -> Color {
        enabled ? (active ? activeContentColor : inactiveContentColor) : (active ? disabledActiveContentColor : disabledInactiveContentColor)
    }
    func containerColor(_ enabled: Bool, _ active: Bool) -> Color {
        enabled ? (active ? activeContainerColor : inactiveContainerColor) : (active ? disabledActiveContainerColor : disabledInactiveContainerColor)
    }
    public func copy(activeContainerColor: Color? = nil, activeContentColor: Color? = nil, activeBorderColor: Color? = nil, inactiveContainerColor: Color? = nil, inactiveContentColor: Color? = nil, inactiveBorderColor: Color? = nil, disabledActiveContainerColor: Color? = nil, disabledActiveContentColor: Color? = nil, disabledActiveBorderColor: Color? = nil, disabledInactiveContainerColor: Color? = nil, disabledInactiveContentColor: Color? = nil, disabledInactiveBorderColor: Color? = nil) -> SegmentedButtonColors {
        SegmentedButtonColors(activeContainerColor: activeContainerColor ?? self.activeContainerColor, activeContentColor: activeContentColor ?? self.activeContentColor, activeBorderColor: activeBorderColor ?? self.activeBorderColor, inactiveContainerColor: inactiveContainerColor ?? self.inactiveContainerColor, inactiveContentColor: inactiveContentColor ?? self.inactiveContentColor, inactiveBorderColor: inactiveBorderColor ?? self.inactiveBorderColor, disabledActiveContainerColor: disabledActiveContainerColor ?? self.disabledActiveContainerColor, disabledActiveContentColor: disabledActiveContentColor ?? self.disabledActiveContentColor, disabledActiveBorderColor: disabledActiveBorderColor ?? self.disabledActiveBorderColor, disabledInactiveContainerColor: disabledInactiveContainerColor ?? self.disabledInactiveContainerColor, disabledInactiveContentColor: disabledInactiveContentColor ?? self.disabledInactiveContentColor, disabledInactiveBorderColor: disabledInactiveBorderColor ?? self.disabledInactiveBorderColor)
    }
}
#endif
