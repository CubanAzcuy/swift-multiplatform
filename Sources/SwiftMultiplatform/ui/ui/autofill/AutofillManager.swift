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

// Modified for SwiftMultiplatform: translated to Swift. AutofillManager.kt, LocalAutofillManager and the foundation's AutofillHighlight.kt.
// The platform half is AndroidAutofillManager in Kotlin.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Ends an autofill session: `commit` asks the service to save what was typed, `cancel` to forget it.
public final class AutofillManager {
    nonisolated(unsafe) static let shared = AutofillManager()
    #if os(Android) || os(Linux)
    public func commit() { ComposeView.current?.ime(.autofillCommit) }
    public func cancel() { ComposeView.current?.ime(.autofillCancel) }
    #else
    public func commit() {}
    public func cancel() {}
    #endif
}

private let autofillHighlightColor = Color(0x4dffeb3b)

/// What is drawn over a field that autofill has just filled; on Apple the system draws its own, and these are not read.
public let LocalAutofillHighlightBrush = compositionLocalOf { Brush.solid(autofillHighlightColor) }
/// The older form of LocalAutofillHighlightBrush: a colour set here still wins.
public let LocalAutofillHighlightColor = compositionLocalOf { autofillHighlightColor }

#if os(Android) || os(Linux)
public let LocalAutofillManager = staticCompositionLocalOf { AutofillManager.shared as AutofillManager? }

func resolveAutofillHighlight(brush: Brush, color: Color) -> Brush { color != autofillHighlightColor ? .solid(color) : brush }
#else
/// Nil on Apple's systems, as where Android has no autofill: they offer to save a password by themselves when its field goes away.
public let LocalAutofillManager = staticCompositionLocalOf { nil as AutofillManager? }
#endif
#endif
