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
import SwiftMultiplatform

/// Compose's MaterialTheme: colours, shapes and text styles for the Material components inside `content`.
@_disfavoredOverload
public func MaterialTheme(colorScheme: MaterialColorScheme? = nil, motionScheme: MotionScheme? = nil, shapes: MaterialShapes? = nil, typography: MaterialTypography? = nil,
                          file: StaticString = #fileID, line: UInt = #line,
                          column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [colorScheme as Any, motionScheme as Any, shapes as Any, typography as Any, SameClosure(f: content)]) {
        let scheme = colorScheme ?? LocalMaterialColorScheme.current
        let type = typography ?? LocalMaterialTypography.current
        let shapes = shapes ?? LocalMaterialShapes.current, motion = motionScheme ?? LocalMotionScheme.current
        CompositionLocalProvider(MaterialThemeValues.LocalMaterialTheme.provides(MaterialThemeValues.Values(colorScheme: scheme, typography: type, shapes: shapes, motionScheme: motion)),
                                 LocalMaterialColorScheme.provides(scheme), LocalMaterialTypography.provides(type),
                                 LocalMaterialShapes.provides(shapes), LocalIndication.provides(ripple()),
                                 LocalMotionScheme.provides(motion),
                                 LocalTextSelectionColors.provides(TextSelectionColors(handleColor: scheme.primary, backgroundColor: scheme.primary.copy(alpha: 0.4))),
                                 LocalTextStyle.provides(LocalTextStyle.current.merge(type.bodyLarge)), content: content)
    }
}

/// Material 3 Expressive: livelier springs and colours by default. Inside another one it keeps what that one set.
public func MaterialExpressiveTheme(colorScheme: MaterialColorScheme? = nil, motionScheme: MotionScheme? = nil, shapes: MaterialShapes? = nil,
                                    typography: MaterialTypography? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                    content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [colorScheme as Any, motionScheme as Any, shapes as Any, typography as Any, SameClosure(f: content)]) {
        if LocalUsingExpressiveTheme.current {
            MaterialTheme(colorScheme: colorScheme, motionScheme: motionScheme, shapes: shapes, typography: typography, file: file, line: line, column: column, content: content)
        } else {
            CompositionLocalProvider(LocalUsingExpressiveTheme.provides(true)) {
                MaterialTheme(colorScheme: colorScheme ?? expressiveLightColorScheme(), motionScheme: motionScheme ?? .expressive(), shapes: shapes ?? MaterialShapes(),
                              typography: typography ?? MaterialTypography(), file: file, line: line, column: column, content: content)
            }
        }
    }
}
let LocalUsingExpressiveTheme = staticCompositionLocalOf { false }

public enum MaterialThemeValues {
    /// The whole theme as one value, as `MaterialTheme.Values`.
    public struct Values: Equatable {
        public let colorScheme: MaterialColorScheme, typography: MaterialTypography, shapes: MaterialShapes, motionScheme: MotionScheme
        public init(colorScheme: MaterialColorScheme = lightColorScheme(), typography: MaterialTypography = MaterialTypography(),
                    shapes: MaterialShapes = MaterialShapes(), motionScheme: MotionScheme = .standard()) {
            self.colorScheme = colorScheme; self.typography = typography; self.shapes = shapes; self.motionScheme = motionScheme
        }
    }
    public static var LocalMaterialTheme: CompositionLocal<Values> { localMaterialTheme }
    public static var colorScheme: MaterialColorScheme { LocalMaterialColorScheme.current }
    public static var motionScheme: MotionScheme { LocalMotionScheme.current }
    public static var shapes: MaterialShapes { LocalMaterialShapes.current }
    public static var typography: MaterialTypography { LocalMaterialTypography.current }
}
nonisolated(unsafe) private let localMaterialTheme = staticCompositionLocalOf { MaterialThemeValues.Values() }
#endif
