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
// Modified for MetalCompose: translated to Swift. Not here yet: the choice of motion scheme (it is the standard one).
#if os(Android)
import ComposeFoundation
import MetalComposeRuntime

/// Compose's MaterialTheme: colours, shapes and text styles for the Material components inside `content`.
public func MaterialTheme(colorScheme: MaterialColorScheme? = nil, shapes: MaterialShapes? = nil, typography: MaterialTypography? = nil,
                          file: StaticString = #fileID, line: UInt = #line,
                          column: UInt = #column, content: @escaping () -> Void) {
    let scheme = colorScheme ?? LocalMaterialColorScheme.current
    let type = typography ?? LocalMaterialTypography.current
    CompositionLocalProvider(LocalMaterialColorScheme.provides(scheme), LocalMaterialTypography.provides(type),
                             LocalMaterialShapes.provides(shapes ?? LocalMaterialShapes.current), LocalIndication.provides(ripple()),
                             LocalTextStyle.provides(LocalTextStyle.current.merge(type.bodyLarge)), content: content)
}

public enum MaterialThemeValues {
    public static var colorScheme: MaterialColorScheme { LocalMaterialColorScheme.current }
    public static var shapes: MaterialShapes { LocalMaterialShapes.current }
    public static var typography: MaterialTypography { LocalMaterialTypography.current }
}
#endif
