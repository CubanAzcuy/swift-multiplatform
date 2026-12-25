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
// Modified for SwiftMultiplatform: DesktopScrollable.desktop.kt's LinuxGnomeConfig, in Swift
// (the smoothing is MouseWheelScrollingLogic.swift).
#if os(Linux)
import SwiftMultiplatformFoundation

enum LinuxGnomeConfig {
    /// AWT's scroll amount for a notch, under X11 (XWindow.java) and Wayland (WLPointerEventDefaultDispatcherBase.java).
    /// Under Wayland that runtime counts a touchpad as 2.8 of SDL's parts of a notch, not 3: SDL doesn't say which of the
    /// two sent a part, so both take 3.
    static let scrollAmount: CGFloat = 3
    /// The formula was determined experimentally based on Ubuntu Nautilus behaviour. `bounds` and the result are pixels.
    static func calculateMouseWheelScroll(_ delta: CGFloat, bounds: CGFloat) -> CGFloat { delta * bounds.squareRoot() * scrollAmount }
}

extension ComposeView {
    /// The wheel at a point in pixels, in notches: right and down are positive. Handlers first, then what scrolls under it.
    @MainActor func scrollWheel(xPx: Float, yPx: Float, notchesX: CGFloat, notchesY: CGFloat, precise: Bool, shift: Bool) {
        let now = frameMillis
        let p = CGPoint(x: CGFloat(xPx) / scale, y: CGFloat(yPx) / scale)
        // As AWT does, Shift turns the wheel sideways.
        let delta = shift && notchesX == 0 ? CGPoint(x: notchesY, y: 0) : CGPoint(x: notchesX, y: notchesY)
        defer { requestFrame() }
        if pointerDispatcher.scroll(at: p, delta: delta, uptime: Int64(now)) { return }
        for (vertical, notches) in [(true, delta.y), (false, delta.x)] where notches != 0 {
            let entries = front(p).scrollChain(at: p, vertical: vertical).drop { e in
                if case .scrollable(let s, _) = e { return notches > 0 ? !s.canScrollForward : !s.canScrollBackward }
                return true
            }
            guard let target = entries.first?.asScrollable, let owner = front(p).owningNode(of: target, at: p, vertical: vertical) else { continue }
            let size = (vertical ? owner.frame.height : owner.frame.width) * scale
            let d = LinuxGnomeConfig.calculateMouseWheelScroll(notches, bounds: size) / scale
            if let w = wheel, w.vertical == vertical, w.chain.target === target { w.add(d, precise: precise, now: now) }
            else {
                guard let c = ScrollChain(entries: Array(entries), vertical: vertical, clock: recomposer.frameClock) else { continue }
                wheel?.stop()
                wheel = DesktopWheelScroll(c, vertical: vertical)
                wheel?.add(d, precise: precise, now: now)
            }
        }
    }
    /// Carries the wheel's scroll on by a frame.
    @MainActor func stepWheel() {
        guard let w = wheel else { return }
        if !w.step(frameMillis) { wheel = nil }
        requestFrame()
    }
    @MainActor func stopWheel() { wheel?.stop(); wheel = nil }
}
#endif
