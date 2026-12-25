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

// Modified for SwiftMultiplatform: the rules of PopupLayout's window (touches outside it, Back) for popups drawn in the same view.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

extension ComposeView {
    /// PopupLayout.onTouchEvent. A finger down outside a popup closes it if it may. A focusable popup keeps that touch from
    /// everything below; for others it goes on to the next window.
    func popupsTouched(outside p: CGPoint) -> Bool {
        for o in overlayNodes.reversed() {
            guard let spec = o.overlay, case .popup = spec.kind, !o.frame.contains(p) else { return false }
            if spec.dismissOnClickOutside { spec.onDismissRequest?(); requestFrame() }
            if spec.keepsOutsideTouches || spec.focusable && !spec.notTouchModal { return true }
        }
        return false
    }
    /// The popup or dialog that gets the keys, Back among them. A popup that isn't focusable never does.
    var focusedWindow: OverlaySpec? { overlayNodes.last { $0.overlay?.focusable == true }?.overlay }
    /// Back goes to the focused window, and no further, whether or not it closes it.
    func backInWindow() -> Bool {
        guard let w = focusedWindow else { return false }
        if w.back?.goBack() == true { return true }      // a handler inside the window comes before its dismissal
        if w.dismissOnBackPress { w.onDismissRequest?() }
        return true
    }
}
#endif
