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
// Modified for SwiftMultiplatform: Apple's form of Compose's request: the UIKit view that takes the keyboard stands for Android's InputConnection.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

#if canImport(UIKit)
/// What an editor gives the keyboard when a session starts.
public protocol PlatformTextInputMethodRequest: AnyObject {
    /// The view that becomes first responder: a `UIKeyInput` or `UITextInput` of the app's own, or, for a
    /// built-in text field, the field's.
    @MainActor func createInputView() -> any UIView & UIKeyInput
}

extension ComposeView {
    /// Starts the keyboard for `request`; the result stops it.
    @MainActor func startInput(_ request: any PlatformTextInputMethodRequest) -> () -> Void {
        let service = textInputService
        let input = request.createInputView()
        if input === service.host {
            // A built-in field has started itself.
            let client = service.host.client
            return { [weak client] in if let client { service.stop(client) } }
        }
        let added = input.superview == nil
        if added { addSubview(input) }
        _ = input.becomeFirstResponder()
        return { [weak self] in
            let was = input.isFirstResponder
            if was { _ = input.resignFirstResponder() }
            if added { input.removeFromSuperview() }
            if was { _ = self?.becomeFirstResponder() }
        }
    }
}
#endif
#endif
