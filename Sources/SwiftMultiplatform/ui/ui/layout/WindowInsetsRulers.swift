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
// Modified for SwiftMultiplatform: translated to Swift. The values come from our own holder of the window's insets; on Apple the source and target of an animation are known for the keyboard.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's WindowInsetsRulers: the edges of what the system covers, for placement blocks. `current` is as it is now, `maximum`
/// as large as it gets, whether it shows or not.
public final class WindowInsetsRulers: CustomStringConvertible {
    public let current: RectRulers, maximum: RectRulers
    public let description: String
    private let parts: [WindowInsetsRulers]
    let source: RectRulers, target: RectRulers
    private init(_ name: String) {
        description = name; parts = []
        current = RectRulers(name); maximum = RectRulers("\(name) maximum"); source = RectRulers("\(name) source"); target = RectRulers("\(name) target")
    }
    private init(_ name: String?, _ rulers: [WindowInsetsRulers]) {
        description = name ?? "innermostOf(\(rulers.map(\.description).joined(separator: ", ")))"; parts = rulers
        current = .innermostOf(rulers.map(\.current)); maximum = .innermostOf(rulers.map(\.maximum)); source = NeverProvidedRectRulers; target = NeverProvidedRectRulers
    }

    public static let CaptionBar = WindowInsetsRulers("caption bar"), DisplayCutout = WindowInsetsRulers("display cutout"), Ime = WindowInsetsRulers("ime")
    public static let MandatorySystemGestures = WindowInsetsRulers("mandatory system gestures"), NavigationBars = WindowInsetsRulers("navigation bars")
    public static let StatusBars = WindowInsetsRulers("status bars"), SystemGestures = WindowInsetsRulers("system gestures")
    public static let TappableElement = WindowInsetsRulers("tappable element"), Waterfall = WindowInsetsRulers("waterfall")
    public static let SystemBars = WindowInsetsRulers("system bars", [StatusBars, NavigationBars, CaptionBar])
    public static let SafeDrawing = WindowInsetsRulers("safe drawing", [StatusBars, NavigationBars, CaptionBar, DisplayCutout, Ime, TappableElement])
    public static let SafeGestures = WindowInsetsRulers("safe gestures", [MandatorySystemGestures, SystemGestures, TappableElement, Waterfall])
    public static let SafeContent = WindowInsetsRulers("safe content", [StatusBars, NavigationBars, CaptionBar, Ime, SystemGestures, MandatorySystemGestures, TappableElement, DisplayCutout, Waterfall])
    public static func innermostOf(_ rulers: WindowInsetsRulers...) -> WindowInsetsRulers { WindowInsetsRulers(nil, rulers) }

    /// How these insets move now.
    public func getAnimation(_ scope: PlacementScope) -> WindowInsetsAnimation {
        if !parts.isEmpty {
            let a = parts.map { $0.getAnimation(scope) }
            return WindowInsetsAnimation(source: source, target: target, isVisible: a.contains { $0.isVisible }, isAnimating: a.contains { $0.isAnimating })
        }
        var top = scope.parent
        while let p = top?.parent { top = p }
        guard let view = top?.rootOwner as? ComposeView else { return WindowInsetsAnimation(source: NeverProvidedRectRulers, target: NeverProvidedRectRulers, isVisible: true) }
        return view.windowInsets.animation(self)
    }
    static let all = [CaptionBar, DisplayCutout, Ime, MandatorySystemGestures, NavigationBars, StatusBars, SystemGestures, TappableElement, Waterfall]
}

/// Compose's WindowInsetsAnimation.
public struct WindowInsetsAnimation {
    /// Where they were and will be, while they move.
    public let source: RectRulers, target: RectRulers
    public var isVisible = true, isAnimating = false
    /// How far it is, from 0 to 1.
    public var fraction: CGFloat = 0
    public var durationMillis: Int64 = 0
    public var alpha: CGFloat = 1
}

let NeverProvidedRectRulers = RectRulers()

/// One for each cutout of the display that can have rulers of its bounds.
let AllDisplayCutoutBoundsRectRulers = (0..<4).map { RectRulers("display cutout rect \($0)") }

public extension PlacementScope {
    /// Compose's `getDisplayCutoutBounds`: rulers of each cutout's bounds, for placement blocks. Android tells them; Apple doesn't.
    func getDisplayCutoutBounds() -> [RectRulers] {
        #if os(Android) || os(Linux)
        var top = parent
        while let p = top?.parent { top = p }
        guard let view = top?.rootOwner as? ComposeView else { return [] }
        usesPosition()
        return Array(AllDisplayCutoutBoundsRectRulers.prefix(view.windowInsets.cutoutBounds.count))
        #else
        return []
        #endif
    }
}

/// The root's: every inset of the window. Only those that somebody reads are looked up.
enum WindowInsetsRulersProvider {
    private static let table: [ObjectIdentifier: (rect: RectRulers, of: WindowInsetsRulers, which: Int)] = {
        var t: [ObjectIdentifier: (RectRulers, WindowInsetsRulers, Int)] = [:]
        for w in WindowInsetsRulers.all { for (i, r) in [w.current, w.maximum, w.source, w.target].enumerated() { for x in [r.left, r.top, r.right, r.bottom] as [Ruler] { t[ObjectIdentifier(x)] = (r, w, i) } } }
        return t
    }()
    #if os(Android) || os(Linux)
    private static let cutoutTable: [ObjectIdentifier: Int] = {
        var t: [ObjectIdentifier: Int] = [:]
        for (i, r) in AllDisplayCutoutBoundsRectRulers.enumerated() { for x in [r.left, r.top, r.right, r.bottom] as [Ruler] { t[ObjectIdentifier(x)] = i } }
        return t
    }()
    #endif
    static func result(_ holder: WindowInsetsHolder) -> MeasureResult {
        var m = MeasureResult(width: 0, height: 0)
        #if os(Android) || os(Linux)
        m.isRulerProvided = { table[ObjectIdentifier($0)] != nil || cutoutTable[ObjectIdentifier($0)] != nil }
        #else
        m.isRulerProvided = { table[ObjectIdentifier($0)] != nil }
        #endif
        m.rulerProvider = { scope, ruler in
            #if os(Android) || os(Linux)
            if let i = cutoutTable[ObjectIdentifier(ruler)] {
                guard i < holder.cutoutBounds.count else { return }
                let r = holder.cutoutBounds[i], of = AllDisplayCutoutBoundsRectRulers[i]
                scope.provides(of.left, r.minX); scope.provides(of.top, r.minY); scope.provides(of.right, r.maxX); scope.provides(of.bottom, r.maxY)
                return
            }
            #endif
            guard let e = table[ObjectIdentifier(ruler)], let v = holder.rulerInsets(e.of, e.which) else { return }
            scope.provides(e.rect.left, v.left); scope.provides(e.rect.top, v.top)
            scope.provides(e.rect.right, scope.coordinates.size.width - v.right); scope.provides(e.rect.bottom, scope.coordinates.size.height - v.bottom)
        }
        return m
    }
}

extension WindowInsetsHolder {
    /// `which`: now, at the most, where the animation began, where it ends.
    func rulerInsets(_ w: WindowInsetsRulers, _ which: Int) -> WindowInsets? {
        #if os(Android) || os(Linux)
        let kinds: (Kind, Kind?)
        switch w {
        case _ where w === WindowInsetsRulers.CaptionBar: kinds = (.captionBar, .captionBarIgnoringVisibility)
        case _ where w === WindowInsetsRulers.DisplayCutout: kinds = (.displayCutout, .displayCutout)
        case _ where w === WindowInsetsRulers.Ime: kinds = (.ime, nil)
        case _ where w === WindowInsetsRulers.MandatorySystemGestures: kinds = (.mandatorySystemGestures, .mandatorySystemGestures)
        case _ where w === WindowInsetsRulers.NavigationBars: kinds = (.navigationBars, .navigationBarsIgnoringVisibility)
        case _ where w === WindowInsetsRulers.StatusBars: kinds = (.statusBars, .statusBarsIgnoringVisibility)
        case _ where w === WindowInsetsRulers.SystemGestures: kinds = (.systemGestures, .systemGestures)
        case _ where w === WindowInsetsRulers.TappableElement: kinds = (.tappableElement, .tappableElementIgnoringVisibility)
        default: kinds = (.waterfall, .waterfall)
        }
        switch which {
        case 0: return self[kinds.0]
        case 1: return kinds.1.map { self[$0] }
        case 2: return course(kinds.0)?.source
        default: return course(kinds.0)?.target
        }
        #else
        if w === WindowInsetsRulers.Ime { return which == 0 ? ime : which == 3 && imeAnimation.isRunning ? WindowInsets(bottom: imeTarget.value) : nil }
        guard which < 2 else { return nil }
        let safe = safeArea.value, status = statusBar.value
        switch w {
        case _ where w === WindowInsetsRulers.StatusBars, _ where w === WindowInsetsRulers.TappableElement: return status
        case _ where w === WindowInsetsRulers.NavigationBars, _ where w === WindowInsetsRulers.MandatorySystemGestures: return safe.only(.bottom)
        case _ where w === WindowInsetsRulers.DisplayCutout: return safe.only(.horizontal).union(status)
        case _ where w === WindowInsetsRulers.SystemGestures: return safe
        default: return .zero
        }
        #endif
    }
    func animation(_ w: WindowInsetsRulers) -> WindowInsetsAnimation {
        #if os(Android) || os(Linux)
        let kind: Kind
        switch w {
        case _ where w === WindowInsetsRulers.CaptionBar: kind = .captionBar
        case _ where w === WindowInsetsRulers.DisplayCutout: kind = .displayCutout
        case _ where w === WindowInsetsRulers.Ime: kind = .ime
        case _ where w === WindowInsetsRulers.MandatorySystemGestures: kind = .mandatorySystemGestures
        case _ where w === WindowInsetsRulers.NavigationBars: kind = .navigationBars
        case _ where w === WindowInsetsRulers.StatusBars: kind = .statusBars
        case _ where w === WindowInsetsRulers.SystemGestures: kind = .systemGestures
        case _ where w === WindowInsetsRulers.TappableElement: kind = .tappableElement
        default: return WindowInsetsAnimation(source: w.source, target: w.target, isVisible: self[.waterfall] != .zero)
        }
        var a = WindowInsetsAnimation(source: w.source, target: w.target, isVisible: isVisible(kind))
        if let c = course(kind) { a.isAnimating = true; a.fraction = c.fraction; a.durationMillis = c.durationMillis; a.alpha = c.alpha }
        return a
        #else
        if w === WindowInsetsRulers.Ime { return WindowInsetsAnimation(source: w.source, target: w.target, isVisible: imeVisible.value, isAnimating: imeAnimation.isRunning) }
        return WindowInsetsAnimation(source: w.source, target: w.target, isVisible: rulerInsets(w, 0) != .zero)
        #endif
    }
}
#endif
