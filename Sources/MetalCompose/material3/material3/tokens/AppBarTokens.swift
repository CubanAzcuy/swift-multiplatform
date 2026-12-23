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
// Modified for MetalCompose: translated to Swift, with AppBarSmallTokens. Only the values used so far.
#if os(Android)
import ComposeFoundation

enum AppBarTokens {
    static func containerColor(_ c: MaterialColorScheme) -> Color { c.surface }
    static func leadingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func onScrollContainerColor(_ c: MaterialColorScheme) -> Color { c.surfaceContainer }
    static func subtitleColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
    static func titleColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func trailingIconColor(_ c: MaterialColorScheme) -> Color { c.onSurfaceVariant }
}
enum AppBarSmallTokens { static let containerHeight: CGFloat = 64 }
#endif
