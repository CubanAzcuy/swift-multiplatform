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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

public func RadioButton(selected: Bool, onClick: (() -> Void)?, modifier: Modifier = .empty, enabled: Bool = true, colors: RadioButtonColors? = nil,
                        interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), modifier, enabled, colors as Any, interactionSource as Any]) {
        let c = (colors ?? RadioButtonDefaults.colors()).color(enabled, selected)
        let dot = animateValueAsState(CGFloat(selected ? 6 : 0), converter: .cgFloat, animationSpec: MotionSchemeKeyTokens.fastSpatial, file: file, line: line, column: column)
        let animated = animateValueAsState(c, converter: .color, animationSpec: enabled ? MotionSchemeKeyTokens.defaultEffects : .snap(), file: file, line: line, column: column)
        var m = modifier
        if let onClick {
            m = m.minimumInteractiveComponentSize(file: file, line: line, column: column)
                .selectable(selected: selected, interactionSource: interactionSource, indication: ripple(bounded: false, radius: RadioButtonTokens.stateLayerSize / 2), enabled: enabled, role: .radioButton,
                            file: file, line: line, column: column, onClick: onClick)
        }
        Canvas(m.wrapContentSize(.center).padding(2).requiredSize(RadioButtonTokens.iconSize), file: file, line: line, column: column) { s in
            let ink = enabled ? animated.value : c, stroke: CGFloat = 2
            s.drawCircle(ink, radius: RadioButtonTokens.iconSize / 2 - stroke / 2, style: .stroke(width: stroke))
            if dot.value > 0 { s.drawCircle(ink, radius: dot.value - stroke / 2) }
        }
    }
}

public struct RadioButtonColors: Equatable {
    public var selectedColor, unselectedColor, disabledSelectedColor, disabledUnselectedColor: Color
    func color(_ enabled: Bool, _ selected: Bool) -> Color { enabled ? (selected ? selectedColor : unselectedColor) : selected ? disabledSelectedColor : disabledUnselectedColor }
}

public enum RadioButtonDefaults {
    public static func colors(selectedColor: Color? = nil, unselectedColor: Color? = nil, disabledSelectedColor: Color? = nil, disabledUnselectedColor: Color? = nil) -> RadioButtonColors {
        let c = LocalMaterialColorScheme.current
        return RadioButtonColors(selectedColor: selectedColor ?? RadioButtonTokens.selectedIconColor(c), unselectedColor: unselectedColor ?? RadioButtonTokens.unselectedIconColor(c),
                                 disabledSelectedColor: disabledSelectedColor ?? RadioButtonTokens.disabledSelectedIconColor(c).copy(alpha: RadioButtonTokens.disabledSelectedIconOpacity),
                                 disabledUnselectedColor: disabledUnselectedColor ?? RadioButtonTokens.disabledUnselectedIconColor(c).copy(alpha: RadioButtonTokens.disabledUnselectedIconOpacity))
    }
}
#endif
