/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. On Android a view gives AndroidTextToolbar; elsewhere it is nil until an app
// provides one. Text fields show their own menu unless the app provides a toolbar.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The menu over selected text, for an app that draws its own.
public protocol TextToolbar: AnyObject {
    /// `rect`: the selection in root coordinates. A nil action has no item.
    func showMenu(rect: CGRect, onCopyRequested: (() -> Void)?, onPasteRequested: (() -> Void)?, onCutRequested: (() -> Void)?,
                  onSelectAllRequested: (() -> Void)?, onAutofillRequested: (() -> Void)?)
    func showMenu(rect: CGRect, onCopyRequested: (() -> Void)?, onPasteRequested: (() -> Void)?, onCutRequested: (() -> Void)?,
                  onSelectAllRequested: (() -> Void)?)
    func hide()
    var status: TextToolbarStatus { get }
}
public extension TextToolbar {
    func showMenu(rect: CGRect, onCopyRequested: (() -> Void)?, onPasteRequested: (() -> Void)?, onCutRequested: (() -> Void)?,
                  onSelectAllRequested: (() -> Void)?, onAutofillRequested: (() -> Void)?) {
        showMenu(rect: rect, onCopyRequested: onCopyRequested, onPasteRequested: onPasteRequested, onCutRequested: onCutRequested,
                 onSelectAllRequested: onSelectAllRequested)
    }
}

public let LocalTextToolbar = staticCompositionLocalOf { nil as TextToolbar? }
#endif
