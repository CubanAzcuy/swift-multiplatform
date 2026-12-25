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
        let takenOver = wheel.map { NonTouchScrollingLogic.takesOver($0.chain, at: p, on: front(p)) } ?? false
        DesktopWheelScroll2D.heard = nil
        if pointerDispatcher.scroll(at: p, delta: delta, uptime: Int64(now), consumed: takenOver), !takenOver { return }
        if !takenOver, let (heard, size) = DesktopWheelScroll2D.heard {
            let points = CGPoint(x: LinuxGnomeConfig.calculateMouseWheelScroll(delta.x, bounds: size.width * scale) / scale,
                                 y: LinuxGnomeConfig.calculateMouseWheelScroll(delta.y, bounds: size.height * scale) / scale)
            if DesktopWheelScroll2D.takes(heard, points, at: p, on: front(p)) {
                if wheel2D?.logic !== heard { stopWheel(); wheel2D = DesktopWheelScroll2D(heard) }
                wheel2D?.add(points, precise: precise, now: now)
                return
            }
        }
        let vertical = takenOver ? wheel!.vertical : abs(delta.y) >= abs(delta.x)
        let notches = NonTouchScrollingLogic.component(delta, vertical: vertical)
        guard notches != 0 else { return }
        if takenOver {
            if let w = wheel, let d = wheelPoints(notches, of: w.chain.target, at: p, vertical: vertical) { w.add(d, precise: precise, now: now) }
            return
        }
        guard let c = NonTouchScrollingLogic.chain(at: p, on: front(p), vertical: vertical, delta: notches, clock: recomposer.frameClock),
              let d = wheelPoints(notches, of: c.target, at: p, vertical: vertical) else { return }
        wheel?.stop()
        wheel = DesktopWheelScroll(c, vertical: vertical)
        wheel?.add(d, precise: precise, now: now)
    }
    /// How far `notches` move `target`, in points: more in a larger container.
    @MainActor private func wheelPoints(_ notches: CGFloat, of target: Scrollable, at p: CGPoint, vertical: Bool) -> CGFloat? {
        guard let owner = front(p).owningNode(of: target, at: p, vertical: vertical) else { return nil }
        let size = (vertical ? owner.frame.height : owner.frame.width) * scale
        return LinuxGnomeConfig.calculateMouseWheelScroll(notches, bounds: size) / scale
    }
    /// Carries the wheel's scroll on by a frame.
    @MainActor func stepWheel() {
        if let w = wheel2D { if !w.step(frameMillis) { wheel2D = nil }; requestFrame() }
        guard let w = wheel else { return }
        if !w.step(frameMillis) { wheel = nil }
        requestFrame()
    }
    @MainActor func stopWheel() { wheel?.stop(); wheel = nil; wheel2D?.stop(); wheel2D = nil }
}
#endif
