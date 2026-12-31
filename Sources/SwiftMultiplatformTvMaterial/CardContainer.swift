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

/// A card with only the picture in it, and its title below, outside the card.
public func StandardCardContainer(imageCard: @escaping (MutableInteractionSource) -> Void, title: @escaping () -> Void, modifier: Modifier = .empty, subtitle: @escaping () -> Void = {},
                                  description: @escaping () -> Void = {}, contentColor: CardContainerColors? = nil, interactionSource: MutableInteractionSource? = nil,
                                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameFunction(imageCard), SameClosure(f: title), modifier, SameClosure(f: subtitle), SameClosure(f: description), contentColor as Any, interactionSource as Any]) {
        let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = interactionSource ?? own
        Column(modifier) {
            Box(contentAlignment: CardDefaults.ContentImageAlignment) { imageCard(source) }
            Column(.align(.center), horizontalAlignment: .center) { CardContainerContent(source, title, subtitle, description, contentColor) }
        }
    }
}

/// The same with the title beside the card.
public func WideCardContainer(imageCard: @escaping (MutableInteractionSource) -> Void, title: @escaping () -> Void, modifier: Modifier = .empty, subtitle: @escaping () -> Void = {},
                              description: @escaping () -> Void = {}, contentColor: CardContainerColors? = nil, interactionSource: MutableInteractionSource? = nil,
                              file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameFunction(imageCard), SameClosure(f: title), modifier, SameClosure(f: subtitle), SameClosure(f: description), contentColor as Any, interactionSource as Any]) {
        let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }, source = interactionSource ?? own
        Row(modifier) {
            Box(contentAlignment: CardDefaults.ContentImageAlignment) { imageCard(source) }
            Column { CardContainerContent(source, title, subtitle, description, contentColor) }
        }
    }
}

/// Its own scope: the focus changes the text's colour, not the card.
private func CardContainerContent(_ source: MutableInteractionSource, _ title: @escaping () -> Void, _ subtitle: @escaping () -> Void, _ description: @escaping () -> Void, _ contentColor: CardContainerColors?,
                                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [source, SameClosure(f: title), SameClosure(f: subtitle), SameClosure(f: description), contentColor as Any]) {
        let color = (contentColor ?? CardContainerDefaults.contentColor()).color(focused: source.collectIsFocusedAsState().value, pressed: source.collectIsPressedAsState().value)
        CompositionLocalProvider(LocalContentColor.provides(color)) { CardContent(title, subtitle, description) }
    }
}

public enum CardContainerDefaults {
    public static func contentColor(contentColor: Color? = nil, focusedContentColor: Color? = nil, pressedContentColor: Color? = nil) -> CardContainerColors {
        let contentColor = contentColor ?? MaterialThemeValues.colorScheme.onSurface
        let focusedContentColor = focusedContentColor ?? contentColor
        let pressedContentColor = pressedContentColor ?? focusedContentColor
        return CardContainerColors(contentColor: contentColor, focusedContentColor: focusedContentColor, pressedContentColor: pressedContentColor)
    }
}

public struct CardContainerColors: Equatable {
    let contentColor, focusedContentColor, pressedContentColor: Color
    func color(focused: Bool, pressed: Bool) -> Color {
        if focused { return focusedContentColor }
        if pressed { return pressedContentColor }
        return contentColor
    }
}
#endif
