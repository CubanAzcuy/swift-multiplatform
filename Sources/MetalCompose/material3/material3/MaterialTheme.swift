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
// Modified for MetalCompose: translated to Swift. So far colours only; typography, shapes and motion follow.
#if os(Android)
import ComposeFoundation
import MetalComposeRuntime

/// Compose's MaterialTheme: colours for the Material components inside `content`.
public func MaterialTheme(colorScheme: MaterialColorScheme? = nil, file: StaticString = #fileID, line: UInt = #line,
                          column: UInt = #column, content: @escaping () -> Void) {
    let scheme = colorScheme ?? LocalMaterialColorScheme.current
    CompositionLocalProvider(LocalMaterialColorScheme.provides(scheme), LocalContentColor.provides(scheme.onSurface), content: content)
}

public enum MaterialThemeValues {
    public static var colorScheme: MaterialColorScheme { LocalMaterialColorScheme.current }
}
#endif
