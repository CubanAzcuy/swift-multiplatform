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
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

public func RadioButton(selected: Bool, onClick: (() -> Void)?, modifier: Modifier = .empty, enabled: Bool = true, colors: RadioButtonColors? = nil,
                        interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [selected, SameClosure(f: onClick), modifier, enabled, colors as Any, interactionSource as Any]) {
        let c = (colors ?? RadioButtonDefaults.colors()).radioColor(enabled, selected), spec = AnimationSpec.tween(durationMillis: RadioAnimationDuration)
        let dotRadius = animateValueAsState(selected ? RadioButtonDotSize / 2 : 0, converter: .cgFloat, animationSpec: spec, file: file, line: line, column: column)
        let animated = enabled ? animateValueAsState(c, converter: .color, animationSpec: spec, file: file, line: line, column: column &+ 1) : nil
        var m = modifier
        if let onClick {
            m = m.selectable(selected: selected, interactionSource: interactionSource, indication: nil, enabled: enabled, role: .radioButton, file: file, line: line, column: column, onClick: onClick)
        }
        Canvas(m.wrapContentSize(.center).padding(RadioButtonPadding).requiredSize(RadioButtonTokens.IconSize), file: file, line: line, column: column) { s in
            let ink = animated?.value ?? c
            s.drawCircle(ink, radius: RadioButtonTokens.IconSize / 2 - RadioStrokeWidth / 2, style: .stroke(width: RadioStrokeWidth))
            if dotRadius.value > 0 { s.drawCircle(ink, radius: dotRadius.value - RadioStrokeWidth / 2) }
        }
    }
}

public enum RadioButtonDefaults {
    public static func colors(selectedColor: Color? = nil, unselectedColor: Color? = nil, disabledSelectedColor: Color? = nil, disabledUnselectedColor: Color? = nil) -> RadioButtonColors {
        let c = LocalMaterialColorScheme.current
        return RadioButtonColors(selectedColor: selectedColor.or(c.fromToken(RadioButtonTokens.SelectedIconColor)), unselectedColor: unselectedColor.or(c.fromToken(RadioButtonTokens.UnselectedIconColor)),
                                 disabledSelectedColor: disabledSelectedColor.or(c.fromToken(RadioButtonTokens.DisabledSelectedIconColor).copy(alpha: RadioButtonTokens.DisabledSelectedIconOpacity)),
                                 disabledUnselectedColor: disabledUnselectedColor.or(c.fromToken(RadioButtonTokens.DisabledUnselectedIconColor).copy(alpha: RadioButtonTokens.DisabledUnselectedIconOpacity)))
    }
}

/// The colours of a radio button in its states.
public struct RadioButtonColors: Equatable {
    public let selectedColor, unselectedColor, disabledSelectedColor, disabledUnselectedColor: Color
    public init(selectedColor: Color, unselectedColor: Color, disabledSelectedColor: Color, disabledUnselectedColor: Color) {
        self.selectedColor = selectedColor
        self.unselectedColor = unselectedColor
        self.disabledSelectedColor = disabledSelectedColor
        self.disabledUnselectedColor = disabledUnselectedColor
    }
    /// The colours given replace these; one that is `Color.unspecified` doesn't.
    public func copy(selectedColor: Color? = nil, unselectedColor: Color? = nil, disabledSelectedColor: Color? = nil, disabledUnselectedColor: Color? = nil) -> RadioButtonColors {
        RadioButtonColors(selectedColor: selectedColor.or(self.selectedColor), unselectedColor: unselectedColor.or(self.unselectedColor),
                          disabledSelectedColor: disabledSelectedColor.or(self.disabledSelectedColor),
                          disabledUnselectedColor: disabledUnselectedColor.or(self.disabledUnselectedColor))
    }
    func radioColor(_ enabled: Bool, _ selected: Bool) -> Color {
        enabled ? (selected ? selectedColor : unselectedColor) : selected ? disabledSelectedColor : disabledUnselectedColor
    }
}

private let RadioAnimationDuration = 100
private let RadioButtonPadding: CGFloat = 2, RadioButtonDotSize: CGFloat = 12, RadioStrokeWidth: CGFloat = 2
#endif
