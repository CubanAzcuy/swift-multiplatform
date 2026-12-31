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
// Modified for SwiftMultiplatform: the parts of PopupLayout and DialogWrapper that Swift decides: where a window goes, and what it is told.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// What Android's window of one popup or dialog gets, where it has one.
package struct AndroidWindowAttributes: Equatable {
    var securePolicy = SecureFlagPolicy.inherit
    var excludeFromSystemGesture = false
    var usePlatformDefaultWidth = false
    var windowType = 1002
    var blurBehindRadius = CGFloat.nan, scrimAlpha = Float.nan
    #if os(Android)
    var token: JavaObject?
    #endif
    /// An edge to edge dialog's own system bars: dark icons.
    package var darkStatusBarIcons = false, darkNavigationBarIcons = false
    init() {}
    package init(_ p: PopupProperties) {
        securePolicy = p.securePolicy; excludeFromSystemGesture = p.excludeFromSystemGesture; usePlatformDefaultWidth = p.usePlatformDefaultWidth
        blurBehindRadius = p.blurBehindRadius; scrimAlpha = p.scrimAlpha; windowType = p.windowType
        #if os(Android)
        token = p.windowToken
        #endif
    }
    /// A dialog darkens with its own layer, and its window covers the whole screen.
    package init(_ p: DialogProperties) {
        securePolicy = p.securePolicy; windowType = p.windowType; blurBehindRadius = p.blurBehindRadius
        #if os(Android)
        token = p.windowToken
        #endif
    }
    package static func == (a: AndroidWindowAttributes, b: AndroidWindowAttributes) -> Bool {
        #if os(Android)
        if a.token !== b.token { return false }
        #endif
        return a.securePolicy == b.securePolicy && a.excludeFromSystemGesture == b.excludeFromSystemGesture && a.usePlatformDefaultWidth == b.usePlatformDefaultWidth && a.windowType == b.windowType
            && a.darkStatusBarIcons == b.darkStatusBarIcons && a.darkNavigationBarIcons == b.darkNavigationBarIcons
            && a.blurBehindRadius.bitPattern == b.blurBehindRadius.bitPattern && a.scrimAlpha.bitPattern == b.scrimAlpha.bitPattern
    }
}

/// The bits of one window in the list Kotlin gets. Same numbers in AndroidPopup.android.kt.
enum AndroidWindowFlag {
    static let focusable: Int32 = 1, notTouchModal: Int32 = 2, secureOn: Int32 = 4, secureOff: Int32 = 8
    static let excludeGestures: Int32 = 16, noLimits: Int32 = 32, leaving: Int32 = 64
    static let darkStatusBarIcons: Int32 = 128, darkNavigationBarIcons: Int32 = 256
}

extension ComposeView {
    /// Where popups and dialogs are laid out, in the view's own coordinates: the view, or with windows of their own the
    /// window the view is in.
    var overlayArea: CGRect {
        windowsArea ?? CGRect(origin: .zero, size: bounds.size)
    }

    /// One window's words: its layer, its semantics node, 0 popup or 1 dialog, x, y, width and height in pixels from the
    /// view's corner, the flags, the blur's radius in pixels, the dim behind it (-1: none) and the window's type.
    func windowWords(_ o: LayoutNode, layer: Int32) -> [Int32] {
        guard let spec = o.overlay else { return [] }
        var dialog: Int32 = 0, flags: Int32 = 0
        if spec.kind.hasDialogWindow { dialog = 1 }
        if spec.focusable { flags |= AndroidWindowFlag.focusable }
        if spec.notTouchModal { flags |= AndroidWindowFlag.notTouchModal }
        if spec.window.securePolicy == .secureOn { flags |= AndroidWindowFlag.secureOn }
        if spec.window.securePolicy == .secureOff { flags |= AndroidWindowFlag.secureOff }
        if spec.window.excludeFromSystemGesture { flags |= AndroidWindowFlag.excludeGestures }
        if !spec.clipping || spec.placing?.clipping == false { flags |= AndroidWindowFlag.noLimits }
        if spec.window.darkStatusBarIcons { flags |= AndroidWindowFlag.darkStatusBarIcons }
        if spec.window.darkNavigationBarIcons { flags |= AndroidWindowFlag.darkNavigationBarIcons }
        let r = o.frame
        func px(_ v: CGFloat) -> Int32 { Int32((v * scale).rounded()) }
        let blur = spec.window.blurBehindRadius.isNaN ? -1 : px(spec.window.blurBehindRadius)
        let dim = spec.window.scrimAlpha.isNaN ? -1 : spec.window.scrimAlpha
        return [layer, o.semanticsId, dialog, px(r.minX), px(r.minY), px(r.width), px(r.height), flags, blur, Int32(bitPattern: dim.bitPattern), Int32(truncatingIfNeeded: spec.window.windowType)]
    }

    /// Adds the list of windows to the frame when it changed. A dialog on its way out keeps the window it had.
    func writeWindows(_ overlays: [LayoutNode], leaving: [RenderNode]) {
        var list: [Int32] = []
        if windowsArea != nil {
            var kept: [Int32: [Int32]] = [:]
            for l in leaving {
                guard var w = leavingWindows[l.id] else { continue }
                w[7] = w[7] & ~AndroidWindowFlag.focusable | AndroidWindowFlag.leaving
                list += w; kept[l.id] = w
            }
            for o in overlays {
                guard let layer = o.isolationLayer?.id else { continue }
                let w = windowWords(o, layer: layer)
                if w.isEmpty { continue }
                #if os(Android)
                // Told before the window is made from the list below.
                if let token = o.overlay?.window.token, leavingWindows[layer] == nil {
                    JavaObject.call("dev.swiftmultiplatform.Bridge", "windowToken", .int(number), .int(layer), .object(token))
                }
                #endif
                list += w; kept[layer] = w
            }
            leavingWindows = kept
        }
        guard list != sentWindows else { return }
        sentWindows = list
        writer.out.append(Op.windows); writer.out.append(Int32(list.count / 11)); writer.out += list
    }

    /// PopupLayout.onTouchEvent's ACTION_OUTSIDE: a finger went down beyond every window of this view.
    public func touchedBeyondWindows() {
        guard let top = overlayNodes.last, let spec = top.overlay, case .popup = spec.kind, spec.dismissOnClickOutside else { return }
        spec.onDismissRequest?(); requestFrame()
    }
}
#endif
