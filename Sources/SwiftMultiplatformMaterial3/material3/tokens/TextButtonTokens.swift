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
// Modified for SwiftMultiplatform: converted to Swift by script, values unchanged.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform

enum TextButtonTokens {
    static func disabledContainerColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledContainerOpacity: Float { 0.1 }
    static func disabledIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static var disabledIconOpacity: Float { 0.38 }
    static func disabledLabelColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static var disabledLabelOpacity: Float { 0.38 }
    static func focusedIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func focusedLabelColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func hoveredIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func hoveredLabelColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func iconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func labelColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func pressedIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func pressedLabelColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
}
#endif
