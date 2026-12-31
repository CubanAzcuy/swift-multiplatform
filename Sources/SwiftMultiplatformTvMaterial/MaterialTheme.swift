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
// Modified for SwiftMultiplatform: translated to Swift. The current theme is read through MaterialThemeValues, as in the phone's Material.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Compose's MaterialTheme for Android TV: colours, shapes and text styles for the components inside `content`.
public func MaterialTheme(colorScheme: MaterialColorScheme? = nil, shapes: MaterialShapes? = nil, typography: MaterialTypography? = nil,
                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [colorScheme as Any, shapes as Any, typography as Any, SameClosure(f: content)]) {
        let scheme = colorScheme ?? LocalMaterialColorScheme.current, type = typography ?? LocalMaterialTypography.current
        CompositionLocalProvider(LocalMaterialColorScheme.provides(scheme), LocalMaterialShapes.provides(shapes ?? LocalMaterialShapes.current),
                                 LocalTextSelectionColors.provides(TextSelectionColors(handleColor: scheme.primary, backgroundColor: scheme.primary.copy(alpha: TextSelectionBackgroundOpacity))),
                                 LocalMaterialTypography.provides(type), LocalTextStyle.provides(LocalTextStyle.current.merge(type.bodyLarge)),
                                 file: file, line: line, column: column, content: content)
    }
}

/// The theme in use, Compose's `MaterialTheme.colorScheme` and so on.
public enum MaterialThemeValues {
    public static var colorScheme: MaterialColorScheme { LocalMaterialColorScheme.current }
    public static var typography: MaterialTypography { LocalMaterialTypography.current }
    public static var shapes: MaterialShapes { LocalMaterialShapes.current }
}
let TextSelectionBackgroundOpacity: Float = 0.4
#endif
