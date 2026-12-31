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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

/// A scrim behind a levitated pane, for `AdaptStrategy.Levitate(scrim:)`.
public func LevitatedPaneScrim(modifier: Modifier = .empty, onClick: (() -> Void)? = nil, color: Color = LevitatedPaneScrimDefaults.Color) {
    var m = modifier.fillMaxSize().background(color)
    if onClick != nil { m = m.clearAndSetSemantics { _ in } }     // no accessibility click for a scrim that does something
    Box(m.clickable(interactionSource: nil, indication: nil, onClick: onClick ?? {})) {}
}

public enum LevitatedPaneScrimDefaults {
    public static let Color = SwiftMultiplatform.Color.black.copy(alpha: 0.32)
}
#endif
