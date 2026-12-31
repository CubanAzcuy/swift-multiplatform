/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: ComposeView without a window, for tests on Linux.
#if os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// libdispatch's own way to run what waits on the main queue, as on Android.
@_silgen_name("_dispatch_main_queue_callback_4CF") private func drainMainQueue(_ msg: UnsafeMutableRawPointer?)

/// A ComposeView with a size and a density, a text measurer that needs no fonts, a clock moved by hand, touches and keys,
/// and the recorded frame as readable text. Call it from the main thread, outside of any main queue block.
@MainActor
final class HeadlessHost {
    let view: ComposeView
    let density: Double
    /// Milliseconds on the hand clock.
    private(set) var now: Int64 = 1000
    /// What Swift told the input method (ImeCall), the clipboard, and the links it opened.
    private(set) var ime: [Int32] = [], opened: [String] = []
    var clipboard: String?
    private let replay = HeadlessFrame()

    init(width: Double = 400, height: Double = 800, density: Double = 1, saved: [UInt8] = [], content: @escaping () -> Void) {
        HeadlessText.connect()
        PointerTimeoutClock.setVirtual(1)
        self.density = density
        view = ComposeView(AndroidWindow(width: width, height: height, density: density, fontScale: 1), saved: saved, content: content)
        // `delay` waits for the hand clock too.
        view.recomposer.frameClock.isVirtual = true
        view.recomposer.frameClock.virtualNanos = { [unowned self] in now * 1_000_000 }
        view.callIme = { [unowned self] what, _, _, _, _ in ime.append(what) }
        view.clipboard = { [unowned self] set in if let set { clipboard = set; return nil }; return clipboard }
        view.openUri = { [unowned self] in opened.append($0); return true }
        view.moveLifecycle(3)
        settle()
    }
    func close() { view.dispose(); PointerTimeoutClock.setVirtual(nil) }

    /// Moves the clock and draws one frame. True when something was drawn anew.
    @discardableResult func frame(_ ms: Int64 = 16) -> Bool {
        now += ms
        PointerTimeoutClock.advance(to: Double(now) / 1000)
        runWaiting()
        guard let words = view.frame(nanos: now * 1_000_000) else { return false }
        let missed = view.layersPassedBy
        precondition(missed.isEmpty, "layers \(missed) have changed and the next frame would not look at them")
        replay.take(words)
        return true
    }
    /// Coroutines hop through the global pool on their way back to the main queue, which takes a moment of real time.
    private func runWaiting() { for _ in 0..<4 { drainMainQueue(nil); usleep(250) } }
    /// Frames of 16 ms for `ms`.
    func advance(_ ms: Int64) { for _ in 0..<(ms + 15) / 16 { frame() } }
    /// Frames until three in a row draw nothing, ten seconds at most.
    func settle() {
        var quiet = 0, frames = 0
        while quiet < 3 && frames < 625 { quiet = frame() ? 0 : quiet + 1; frames += 1 }
    }

    // Touches, in dp.
    func touch(_ action: AndroidTouch, _ x: Double, _ y: Double) {
        now += 8
        PointerTimeoutClock.advance(to: Double(now) / 1000)
        view.touch(action, changed: 0, [AndroidFinger(id: 0, x: Float(x * density), y: Float(y * density), pressure: 1, type: .touch)], uptimeMs: now)
        drainMainQueue(nil)
    }
    func tap(_ x: Double, _ y: Double) { touch(.down, x, y); frame(); touch(.up, x, y); settle() }
    /// A finger moving in steps, then lifted where it stopped.
    func drag(from: (Double, Double), to: (Double, Double), steps: Int = 10, hold ms: Int64 = 0) {
        touch(.down, from.0, from.1); frame()
        if ms > 0 { advance(ms) }
        for i in 1...steps {
            let t = Double(i) / Double(steps)
            touch(.move, from.0 + (to.0 - from.0) * t, from.1 + (to.1 - from.1) * t); frame()
        }
        advance(200)          // at rest, so lifting doesn't fling
        touch(.move, to.0, to.1); touch(.up, to.0, to.1); settle()
    }
    /// Keys of a hardware keyboard, for the focused field.
    func type(_ text: String) {
        for c in text.unicodeScalars { _ = view.key(0, meta: 0, unicode: c.value, down: true); _ = view.key(0, meta: 0, unicode: c.value, down: false); frame() }
        settle()
    }
    /// Android's key code.
    func press(_ code: Int32, meta: Int32 = 0) { _ = view.key(code, meta: meta, unicode: 0, down: true); _ = view.key(code, meta: meta, unicode: 0, down: false); settle() }
    func back() -> Bool { let used = view.goBack(); settle(); return used }

    /// The layers and their commands, pixels.
    func dump() -> String { replay.dump().text }
    /// Where a text is drawn: its middle, in dp. nil when it isn't in the tree.
    func find(_ text: String) -> (x: Double, y: Double)? {
        replay.dump().texts.first { $0.string == text }.map { ($0.x / density, $0.y / density) }
    }
    func shows(_ text: String) -> Bool { find(text) != nil }
}
#endif
