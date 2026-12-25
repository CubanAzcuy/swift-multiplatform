/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: the adjustment comes with the window; no resolver to intercept.
#if os(Android) || os(Linux)

/// What the phone's Bold text setting adds to every weight (Configuration.fontWeightAdjustment, API 31); 0 none.
nonisolated(unsafe) var androidFontWeightAdjustment = 0

func resolvedFontWeight(_ weight: FontWeight) -> FontWeight {
    androidFontWeightAdjustment == 0 ? weight : FontWeight(min(max(weight.weight + androidFontWeightAdjustment, 1), 1000))
}

/// Another adjustment than the window's for a part of the content, as Compose's font resolver takes it from an overridden
/// Context (DeviceConfigurationOverride.FontWeightAdjustment).
let LocalFontWeightAdjustment = staticCompositionLocalOf { nil as Int? }

/// The weights to ask for so that, with the window's adjustment added, the text has the local one.
func locallyAdjustedWeights(_ text: AnnotatedString, _ style: TextStyle) -> (AnnotatedString, TextStyle) {
    guard let local = LocalFontWeightAdjustment.current, local != androidFontWeightAdjustment else { return (text, style) }
    let more = local - androidFontWeightAdjustment
    func adjusted(_ w: FontWeight) -> FontWeight { FontWeight(min(max(w.weight + more, 1), 1000)) }
    var text = text, style = style
    style.role.weight = adjusted(style.role.weight)
    text.spanStyles = text.spanStyles.map { r in
        guard let w = r.item.fontWeight else { return r }
        var item = r.item
        item.fontWeight = adjusted(w)
        return AnnotatedString.Range(item, start: r.start, end: r.end, tag: r.tag)
    }
    text.linkAnnotations = text.linkAnnotations.map { r in
        guard var styles = r.item.styles else { return r }
        func shift(_ s: inout SpanStyle?) { if let w = s?.fontWeight { s?.fontWeight = adjusted(w) } }
        shift(&styles.style); shift(&styles.focusedStyle); shift(&styles.hoveredStyle); shift(&styles.pressedStyle)
        return AnnotatedString.Range(r.item.copy(styles: styles), start: r.start, end: r.end, tag: r.tag)
    }
    return (text, style)
}
#endif
