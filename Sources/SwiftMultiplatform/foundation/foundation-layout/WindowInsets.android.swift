/*
 * Copyright 2022 The Android Open Source Project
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

// Modified for SwiftMultiplatform: WindowInsetsHolder and the insets an app can read, in Swift. The listener is in Kotlin (WindowInsets.android.kt).
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

final class WindowInsetsHolder {
    /// The order in which Kotlin sends them, four numbers each, then a bit for each of the first nine that is visible.
    enum Kind: Int, CaseIterable {
        case captionBar, displayCutout, ime, mandatorySystemGestures, navigationBars, statusBars, systemBars, systemGestures, tappableElement
        case waterfall, imeAnimationSource, imeAnimationTarget
        case captionBarIgnoringVisibility, navigationBarsIgnoringVisibility, statusBarsIgnoringVisibility, systemBarsIgnoringVisibility, tappableElementIgnoringVisibility
    }
    private let insets = Kind.allCases.map { _ in mutableStateOf(WindowInsets.zero) }
    private let visible = mutableStateOf(0)
    subscript(_ k: Kind) -> WindowInsets { insets[k.rawValue].value }
    func isVisible(_ k: Kind) -> Bool { visible.value & (1 << k.rawValue) != 0 }
    /// The keyboard now and at the end of its animation, without observing them.
    var keyboardMoves: Bool { insets[Kind.ime.rawValue].untrackedValue != insets[Kind.imeAnimationTarget.rawValue].untrackedValue }
    var keyboardTarget: CGFloat { insets[Kind.imeAnimationTarget.rawValue].untrackedValue.bottom }

    func update(_ px: UnsafePointer<Int32>, scale: CGFloat) {
        for (i, s) in insets.enumerated() {
            let o = i * 4, v = WindowInsets(left: CGFloat(px[o]) / scale, top: CGFloat(px[o + 1]) / scale, right: CGFloat(px[o + 2]) / scale, bottom: CGFloat(px[o + 3]) / scale)
            if s.untrackedValue != v { s.value = v }
        }
        let now = Int(px[insets.count * 4])
        if visible.untrackedValue != now { visible.value = now }
    }
}

public extension WindowInsets {
    private static var holder: WindowInsetsHolder { LocalWindowInsetsHolder.current }
    static var captionBar: WindowInsets { holder[.captionBar] }
    static var displayCutout: WindowInsets { holder[.displayCutout] }
    static var ime: WindowInsets { holder[.ime] }
    static var mandatorySystemGestures: WindowInsets { holder[.mandatorySystemGestures] }
    static var navigationBars: WindowInsets { holder[.navigationBars] }
    static var statusBars: WindowInsets { holder[.statusBars] }
    static var systemBars: WindowInsets { holder[.systemBars] }
    static var systemGestures: WindowInsets { holder[.systemGestures] }
    static var tappableElement: WindowInsets { holder[.tappableElement] }
    static var waterfall: WindowInsets { holder[.waterfall] }
    static var imeAnimationSource: WindowInsets { holder[.imeAnimationSource] }
    static var imeAnimationTarget: WindowInsets { holder[.imeAnimationTarget] }
    static var captionBarIgnoringVisibility: WindowInsets { holder[.captionBarIgnoringVisibility] }
    static var navigationBarsIgnoringVisibility: WindowInsets { holder[.navigationBarsIgnoringVisibility] }
    static var statusBarsIgnoringVisibility: WindowInsets { holder[.statusBarsIgnoringVisibility] }
    static var systemBarsIgnoringVisibility: WindowInsets { holder[.systemBarsIgnoringVisibility] }
    static var tappableElementIgnoringVisibility: WindowInsets { holder[.tappableElementIgnoringVisibility] }
    static var safeDrawing: WindowInsets { systemBars.union(ime).union(displayCutout) }
    static var safeGestures: WindowInsets { tappableElement.union(mandatorySystemGestures).union(systemGestures).union(waterfall) }
    static var safeContent: WindowInsets { safeDrawing.union(safeGestures) }
    static var isImeVisible: Bool { holder.isVisible(.ime) }
    static var isCaptionBarVisible: Bool { holder.isVisible(.captionBar) }
    static var areStatusBarsVisible: Bool { holder.isVisible(.statusBars) }
    static var areNavigationBarsVisible: Bool { holder.isVisible(.navigationBars) }
    static var areSystemBarsVisible: Bool { holder.isVisible(.systemBars) }
    static var isTappableElementVisible: Bool { holder.isVisible(.tappableElement) }
}
#endif
