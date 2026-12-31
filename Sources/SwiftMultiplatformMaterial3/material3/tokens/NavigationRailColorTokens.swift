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
// Modified for SwiftMultiplatform: converted to Swift by script, values unchanged.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform

enum NavigationRailColorTokens {
    static func itemActiveFocusedStateLayer(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func itemActiveHoveredStateLayer(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func itemActiveIcon(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func itemActiveIndicator(_ c: MaterialColorScheme) -> Color { c.secondaryContainer }
    static func itemActiveLabelText(_ c: MaterialColorScheme) -> Color { c.secondary }
    static func itemActivePressedStateLayer(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func itemInactiveFocusedStateLayer(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func itemInactiveHoveredStateLayer(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
    static func itemInactiveIcon(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemInactiveLabelText(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func itemInactivePressedStateLayer(_ c: MaterialColorScheme) -> Color { c.onSecondaryContainer }
}
#endif
