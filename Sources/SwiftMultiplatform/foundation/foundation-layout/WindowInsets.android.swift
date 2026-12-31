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

package final class WindowInsetsHolder {
    /// The order in which Kotlin sends them, four numbers each, then a bit for each of the first nine that is visible.
    enum Kind: Int, CaseIterable {
        case captionBar, displayCutout, ime, mandatorySystemGestures, navigationBars, statusBars, systemBars, systemGestures, tappableElement
        case waterfall, imeAnimationSource, imeAnimationTarget
        case captionBarIgnoringVisibility, navigationBarsIgnoringVisibility, statusBarsIgnoringVisibility, systemBarsIgnoringVisibility, tappableElementIgnoringVisibility
    }
    private let insets = Kind.allCases.map { _ in mutableStateOf(WindowInsets.zero) }
    private let visible = mutableStateOf(0)
    /// Where the animation of one of the first nine kinds is (ui's WindowInsetsWatcher).
    struct Course: Equatable {
        var fraction: CGFloat, durationMillis: Int64, alpha: CGFloat
        var source: WindowInsets, target: WindowInsets
    }
    private let courses = (0..<9).map { _ in mutableStateOf(Course?.none) }
    func course(_ k: Kind) -> Course? { k.rawValue < courses.count ? courses[k.rawValue].value : nil }
    /// The display's cutouts: their bounds, and their outline where Android gives it, both in points of the window.
    private let bounds = mutableStateOf([CGRect]())
    var cutoutBounds: [CGRect] { bounds.value }
    private let outline = mutableStateOf([CGPoint]())
    private var breaks: [Int] = []
    var cutoutPath: Path? {
        let points = outline.value
        guard !points.isEmpty else { return nil }
        let p = Path()
        var next = 0
        for (i, at) in points.enumerated() {
            if next < breaks.count, breaks[next] == i { next += 1; p.moveTo(at.x, at.y) } else { p.lineTo(at.x, at.y) }
        }
        return p
    }
    subscript(_ k: Kind) -> WindowInsets { insets[k.rawValue].value }
    /// Insets that come from no window, for tests (`DeviceConfigurationOverride.WindowInsets`).
    convenience init(_ values: [Kind: WindowInsets]) {
        self.init()
        for (k, v) in values {
            insets[k.rawValue].value = v
            if k.rawValue < courses.count, v != .zero { visible.value |= 1 << k.rawValue }
        }
    }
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
        func rect(_ o: Int) -> WindowInsets {
            WindowInsets(left: CGFloat(px[o]) / scale, top: CGFloat(px[o + 1]) / scale, right: CGFloat(px[o + 2]) / scale, bottom: CGFloat(px[o + 3]) / scale)
        }
        func float(_ o: Int) -> CGFloat { CGFloat(Float(bitPattern: UInt32(bitPattern: px[o]))) }
        var o = insets.count * 4 + 1
        for s in courses {
            let course = px[o] == 0 ? nil : Course(fraction: float(o + 1), durationMillis: Int64(px[o + 2]), alpha: float(o + 3),
                                                  source: rect(o + 4), target: rect(o + 8))
            if s.untrackedValue != course { s.value = course }
            o += 12
        }
        let cutouts = (0..<Int(px[o])).map { i -> CGRect in
            let r = rect(o + 1 + i * 4)
            return CGRect(x: r.left, y: r.top, width: r.right - r.left, height: r.bottom - r.top)
        }
        if bounds.untrackedValue != cutouts { bounds.value = cutouts }
        o += 1 + 4 * 4
        var points: [CGPoint] = [], starts: [Int] = []
        for i in 0..<Int(px[o]) {
            if px[o + 1 + i * 3] != 0 { starts.append(i) }
            points.append(CGPoint(x: float(o + 2 + i * 3) / scale, y: float(o + 3 + i * 3) / scale))
        }
        if outline.untrackedValue != points { breaks = starts; outline.value = points }
    }
}

public extension WindowInsets {
    private static var holder: WindowInsetsHolder { LocalWindowInsetsHolder.current }
    private static func of(_ kind: WindowInsetsHolder.Kind) -> WindowInsets {
        let h = holder
        return .asking([ObjectIdentifier(h), kind.rawValue]) { h[kind] }
    }
    static var captionBar: WindowInsets { of(.captionBar) }
    static var displayCutout: WindowInsets { of(.displayCutout) }
    static var ime: WindowInsets { of(.ime) }
    static var mandatorySystemGestures: WindowInsets { of(.mandatorySystemGestures) }
    static var navigationBars: WindowInsets { of(.navigationBars) }
    static var statusBars: WindowInsets { of(.statusBars) }
    static var systemBars: WindowInsets { of(.systemBars) }
    static var systemGestures: WindowInsets { of(.systemGestures) }
    static var tappableElement: WindowInsets { of(.tappableElement) }
    static var waterfall: WindowInsets { of(.waterfall) }
    static var imeAnimationSource: WindowInsets { of(.imeAnimationSource) }
    static var imeAnimationTarget: WindowInsets { of(.imeAnimationTarget) }
    static var captionBarIgnoringVisibility: WindowInsets { of(.captionBarIgnoringVisibility) }
    static var navigationBarsIgnoringVisibility: WindowInsets { of(.navigationBarsIgnoringVisibility) }
    static var statusBarsIgnoringVisibility: WindowInsets { of(.statusBarsIgnoringVisibility) }
    static var systemBarsIgnoringVisibility: WindowInsets { of(.systemBarsIgnoringVisibility) }
    static var tappableElementIgnoringVisibility: WindowInsets { of(.tappableElementIgnoringVisibility) }
    static var safeDrawing: WindowInsets { systemBars.union(ime).union(displayCutout) }
    static var safeGestures: WindowInsets { tappableElement.union(mandatorySystemGestures).union(systemGestures).union(waterfall) }
    static var safeContent: WindowInsets { safeDrawing.union(safeGestures) }
    /// The outline of the display's cutouts, from Android 12 (`WindowInsets.cutoutPath`); nil without one.
    static var cutoutPath: Path? { holder.cutoutPath }
    static var isImeVisible: Bool { holder.isVisible(.ime) }
    static var isCaptionBarVisible: Bool { holder.isVisible(.captionBar) }
    static var areStatusBarsVisible: Bool { holder.isVisible(.statusBars) }
    static var areNavigationBarsVisible: Bool { holder.isVisible(.navigationBars) }
    static var areSystemBarsVisible: Bool { holder.isVisible(.systemBars) }
    static var isTappableElementVisible: Bool { holder.isVisible(.tappableElement) }
}
#endif
