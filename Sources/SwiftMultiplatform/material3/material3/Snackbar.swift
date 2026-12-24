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
// Modified for SwiftMultiplatform: translated to Swift; isSnackbarStylingFixEnabled is off, as in the original. Not here yet: the tooltip of the close button.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// A short message at the bottom, with at most one action.
public func Snackbar(_ modifier: Modifier = .empty, action: (() -> Void)? = nil, dismissAction: (() -> Void)? = nil, actionOnNewLine: Bool = false, shape: Shape? = nil, containerColor: Color? = nil,
                     contentColor: Color? = nil, actionContentColor: Color? = nil, dismissActionContentColor: Color? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [modifier, SameClosure(f: action), SameClosure(f: dismissAction), actionOnNewLine, shape as Any, containerColor as Any, contentColor as Any, actionContentColor as Any, dismissActionContentColor as Any, SameClosure(f: content)]) {
        let actionInk = actionContentColor ?? SnackbarDefaults.actionContentColor, closeInk = dismissActionContentColor ?? SnackbarDefaults.dismissActionContentColor
        Surface(modifier, shape: shape ?? SnackbarDefaults.shape, color: containerColor ?? SnackbarDefaults.color, contentColor: contentColor ?? SnackbarDefaults.contentColor,
                shadowElevation: SnackbarTokens.containerElevation, file: file, line: line, column: column) {
            let actionStyle = SnackbarTokens.actionLabelTextFont(LocalMaterialTypography.current)
            CompositionLocalProvider(LocalTextStyle.provides(SnackbarTokens.supportingTextFont(LocalMaterialTypography.current))) {
                let act = action.map { a in { CompositionLocalProvider(LocalContentColor.provides(actionInk), LocalTextStyle.provides(actionStyle), content: a) } }
                let close = dismissAction.map { d in { CompositionLocalProvider(LocalContentColor.provides(closeInk), content: d) } }
                if actionOnNewLine, let act { newLineSnackbar(content, act, close) } else { oneRowSnackbar(content, act, close) }
            }
        }
    }
}

/// What a `SnackbarHost` shows for its message.
public func Snackbar(_ snackbarData: SnackbarData, modifier: Modifier = .empty, actionOnNewLine: Bool = false, shape: Shape? = nil, containerColor: Color? = nil, contentColor: Color? = nil, actionColor: Color? = nil,
                     actionContentColor: Color? = nil, dismissActionContentColor: Color? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [snackbarData, modifier, actionOnNewLine, shape as Any, containerColor as Any, contentColor as Any, actionColor as Any, actionContentColor as Any, dismissActionContentColor as Any]) {
        let v = snackbarData.visuals, ink = actionColor ?? SnackbarDefaults.actionColor
        let action: (() -> Void)? = v.actionLabel.map { label in { TextButton(onClick: { snackbarData.performAction() }, colors: ButtonDefaults.textButtonColors(contentColor: ink)) { Text(label) } } }
        let close: (() -> Void)? = v.withDismissAction ? {
            TooltipBox(positionProvider: TooltipDefaults.rememberTooltipPositionProvider(.above), tooltip: { t in t.PlainTooltipInternal(composeString("m3c_snackbar_dismiss", "Dismiss")) }, state: rememberTooltipState()) {
                IconButton(onClick: { snackbarData.dismiss() }) { Icon(imageVector: MaterialIcons.close, contentDescription: composeString("m3c_snackbar_dismiss", "Dismiss")) }
            }
        } : nil
        Snackbar(modifier.padding(12), action: action, dismissAction: close, actionOnNewLine: actionOnNewLine, shape: shape, containerColor: containerColor, contentColor: contentColor, actionContentColor: actionContentColor,
                 dismissActionContentColor: dismissActionContentColor, file: file, line: line, column: column) { Text(v.message) }
    }
}

private func newLineSnackbar(_ text: @escaping () -> Void, _ action: @escaping () -> Void, _ close: (() -> Void)?) {
    Column(Modifier.empty.widthIn(max: 600).fillMaxWidth().paddingRelative(EdgeInsets(left: 16, bottom: 2))) {
        Box(Modifier.empty.paddingFromBaseline(top: 30, bottom: 12).paddingRelative(EdgeInsets(right: 8)), content: text)
        Box(Modifier.empty.align(.topEnd).paddingRelative(EdgeInsets(right: close == nil ? 8 : 0))) { Row { action(); close?() } }
    }
}

private func oneRowSnackbar(_ text: @escaping () -> Void, _ action: (() -> Void)?, _ close: (() -> Void)?) {
    Layout(Modifier.empty.paddingRelative(EdgeInsets(left: 16, right: close == nil ? 8 : 0)), content: {
        Box(Modifier.empty.layoutId("text").padding(vertical: 6), content: text)
        if let action { Box(Modifier.empty.layoutId("action"), content: action) }
        if let close { Box(Modifier.empty.layoutId("dismissAction"), content: close) }
    }) { (scope: MeasureScope, parts: [Measurable], c: Constraints) -> MeasureResult in
        func part(_ id: String) -> Measurable? { parts.first { $0.layoutId == AnyHashable(id) } }
        let half = PixelGrid.halved, width = min(c.maxW, PixelGrid.round(600)), act = part("action")?.measure(c), close = part("dismissAction")?.measure(c), actW = act?.width ?? 0, closeW = close?.width ?? 0
        let text = part("text")!.measure(Constraints(minW: c.minW, maxW: max(width - actW - closeW - (closeW == 0 ? PixelGrid.round(8) : 0), c.minW), minH: 0, maxH: c.maxH))
        let first = text[FirstBaseline], last = text[LastBaseline], height, textY, actY: CGFloat
        if first == nil || last == nil || first == last {
            height = max(PixelGrid.round(SnackbarTokens.singleLineContainerHeight), max(act?.height ?? 0, close?.height ?? 0))
            textY = half(height - text.height)
            actY = act?[FirstBaseline].map { textY + (first ?? 0) - $0 } ?? 0
        } else {
            textY = PixelGrid.round(30) - (first ?? 0)
            height = max(PixelGrid.round(SnackbarTokens.twoLinesContainerHeight), textY + text.height)
            actY = half(height - (act?.height ?? 0))
        }
        return scope.layout(width, height) { _ in
            text.placeRelative(x: 0, y: textY)
            act?.placeRelative(x: width - closeW - actW, y: actY)
            if let close { close.placeRelative(x: width - closeW, y: half(height - close.height)) }
        }
    }
}

public enum SnackbarDefaults {
    public static var shape: Shape { SnackbarTokens.containerShape(LocalMaterialShapes.current) }
    public static var color: Color { SnackbarTokens.containerColor(LocalMaterialColorScheme.current) }
    public static var contentColor: Color { SnackbarTokens.supportingTextColor(LocalMaterialColorScheme.current) }
    public static var actionColor: Color { SnackbarTokens.actionLabelTextColor(LocalMaterialColorScheme.current) }
    public static var actionContentColor: Color { SnackbarTokens.actionLabelTextColor(LocalMaterialColorScheme.current) }
    public static var dismissActionContentColor: Color { SnackbarTokens.iconColor(LocalMaterialColorScheme.current) }
}
#endif
