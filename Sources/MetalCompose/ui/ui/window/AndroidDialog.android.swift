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

// Modified for MetalCompose: DialogLayout's size and place and DialogWrapper's touch rules, for a dialog drawn in the same view.
#if os(Android)
import ComposeFoundation
import MetalComposeRuntime

/// Android's backgroundDimAmount.
let dialogDim: Float = 0.6
/// Kept from the window: Android's config_prefDialogWidth.
nonisolated(unsafe) var platformDialogWidth: CGFloat = 320

/// Centred between the system bars, as wide as its content up to the platform's width.
func dialogWindow(_ properties: DialogProperties, _ content: () -> Void) {
    Box(Modifier.empty.windowInsetsPadding(.systemBars), contentAlignment: .center) {
        Box(properties.usePlatformDefaultWidth ? Modifier.empty.widthIn(max: platformDialogWidth) : .empty, content: content)
    }
}

/// DialogWrapper.onTouchEvent: closes when a finger goes down and up again outside the content.
struct DialogTouches {
    private var isPressOutside = false
    mutating func touch(_ action: AndroidTouch, _ p: CGPoint, last: Bool, dialog: LayoutNode?) {
        guard let dialog, let spec = dialog.overlay, case .dialog = spec.kind else { isPressOutside = false; return }
        let inside = dialog.children.first?.children.first?.frame.contains(p) ?? false
        if spec.dismissOnClickOutside, !inside {
            if action == .down { isPressOutside = true }
            else if action == .up, last { if isPressOutside { spec.onDismissRequest?() }; isPressOutside = false }
            else if action == .cancel { isPressOutside = false }
        } else if action != .move { isPressOutside = false }
    }
}
#endif
