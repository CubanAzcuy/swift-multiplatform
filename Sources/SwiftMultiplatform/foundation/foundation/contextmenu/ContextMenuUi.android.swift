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
// Modified for SwiftMultiplatform: translated to Swift. The look-up is Kotlin's (ContextMenuUi.android.kt); asked each time a menu opens.
#if os(Android) // Android only
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// The platform popup menu's colours, from the activity's theme.
func computeContextMenuColors() -> ContextMenuColors {
    let words = JavaObject.call("dev.swiftmultiplatform.Bridge", "contextMenuColors").string?.split(separator: " ").compactMap { Int32($0) } ?? []
    guard words.count == 4 else { return .default }
    func color(_ argb: Int32, _ other: Color) -> Color { argb == 0 ? other : Color(UInt32(bitPattern: argb)) }
    let d = ContextMenuColors.default
    let text = color(words[1], d.textColor), disabled = color(words[2], d.disabledTextColor)
    return ContextMenuColors(backgroundColor: color(words[0], d.backgroundColor), textColor: text, iconColor: text,
                             disabledTextColor: disabled, disabledIconColor: disabled)
}
#endif
