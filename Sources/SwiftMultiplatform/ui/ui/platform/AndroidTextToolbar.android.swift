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
// Modified for SwiftMultiplatform: translated to Swift. Kotlin holds the floating action mode (AndroidTextToolbar.android.kt); lengths go to it in pixels.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

#if os(Android)   // Android only
import SwiftMultiplatformRuntime

/// Android's floating toolbar over selected text, as `LocalTextToolbar` gives it.
final class AndroidTextToolbar: TextToolbar {
    private weak var view: ComposeView?
    private var actions: [(() -> Void)?] = []
    private(set) var status = TextToolbarStatus.Hidden

    init(view: ComposeView) { self.view = view }

    func showMenu(rect: CGRect, onCopyRequested: (() -> Void)?, onPasteRequested: (() -> Void)?, onCutRequested: (() -> Void)?,
                  onSelectAllRequested: (() -> Void)?) {
        showMenu(rect: rect, onCopyRequested: onCopyRequested, onPasteRequested: onPasteRequested, onCutRequested: onCutRequested,
                 onSelectAllRequested: onSelectAllRequested, onAutofillRequested: nil)
    }
    func showMenu(rect: CGRect, onCopyRequested: (() -> Void)?, onPasteRequested: (() -> Void)?, onCutRequested: (() -> Void)?,
                  onSelectAllRequested: (() -> Void)?, onAutofillRequested: (() -> Void)?) {
        guard let view else { return }
        actions = [onCopyRequested, onPasteRequested, onCutRequested, onSelectAllRequested, onAutofillRequested]
        let items = actions.indices.reduce(0) { actions[$1] == nil ? $0 : $0 | 1 << $1 }
        let px = view.scale
        func half(_ x: CGFloat) -> Int { max(0, min(0x7fff, Int((x * px).rounded()))) }
        status = .Shown
        view.ime(.textToolbar, items, Int((rect.minX * px).rounded()), Int((rect.minY * px).rounded()), half(rect.width) << 16 | half(rect.height))
    }
    func hide() {
        guard status == .Shown else { return }
        status = .Hidden; actions = []
        view?.ime(.textToolbar)
    }
    /// The item chosen; -1: the toolbar went away by itself.
    func chose(_ item: Int) {
        guard item >= 0 else { status = .Hidden; return }
        if actions.indices.contains(item) { actions[item]?() }
    }
}
#endif
#endif
