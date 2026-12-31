/*
 * Copyright 2025 The Android Open Source Project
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

enum ReorderListTokens {
    static func itemContainerColor(_ c: MaterialColorScheme) -> Color { c.tertiaryContainer }
    static func itemDropZoneColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainerLow }
    static func itemLabelTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemLeadingIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemOverlineColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerLarge) }
    static func itemSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemTrailingIconColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
    static func itemTrailingSupportingTextColor(_ c: MaterialColorScheme) -> Color { c.onTertiaryContainer }
}
#endif
