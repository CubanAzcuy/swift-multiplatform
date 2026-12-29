/*
 * Copyright 2019 The Android Open Source Project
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
// Modified for SwiftMultiplatform: what ui-test needs on Linux: the main thread's queue, a view without a window, and its pixels, drawn by Skia.
#if os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#if canImport(SwiftMultiplatformSkia)
import SwiftMultiplatformSkia
#endif

@_silgen_name("_dispatch_main_queue_callback_4CF") private func drainMainQueue(_ msg: UnsafeMutableRawPointer?)

/// Coroutines hop through the global pool on their way back to the main queue, which takes a moment of real time.
/// The queue is not drained from inside one of its own blocks: call a test from the main thread itself.
func drainTestMainQueue(_ seconds: Double) {
    drainMainQueue(nil)
    usleep(useconds_t(max(250, seconds * 1e6)))
}

func logTest(_ tag: String, _ message: String) { print("\(tag): \(message)") }

extension ComposeUiTest {
    /// A ComposeView no window shows, with a number of its own above those of windows.
    func headlessHost(_ content: @escaping () -> Void) -> ComposeView {
        #if canImport(SwiftMultiplatformSkia)
        SkiaPlayer.connect()
        #else
        HeadlessText.connect()
        #endif
        Self.hostNumber += 1
        let view = ComposeView(AndroidWindow(width: size.width, height: size.height, density: Self.hostDensity, fontScale: 1), number: Self.hostNumber, saved: [], content: content)
        // At most the size of the test, as Compose's test activity and its image scene lay out their content.
        _ = view.measure(minW: 0, maxW: Int32((size.width * Self.hostDensity).rounded()), minH: 0, maxH: Int32((size.height * Self.hostDensity).rounded()))
        return view
    }
    nonisolated(unsafe) private static var hostNumber: Int32 = 1_000_000

    /// `view`'s pixels in `rect` (dp), with everything that lies over them; nil without Skia.
    func captureOnLinux(_ view: ComposeView, _ rect: CGRect) -> ImageBitmap? {
        #if canImport(SwiftMultiplatformSkia)
        let player = pictures[view.number] ?? TestPicture()
        pictures[view.number] = player
        return player.capture(view, rect)
        #else
        return nil
        #endif
    }
}

#if canImport(SwiftMultiplatformSkia)
/// Plays what one test view has recorded since it was made.
final class TestPicture {
    private let player = sc_player_new()
    deinit { sc_player_free(player) }

    func capture(_ view: ComposeView, _ rect: CGRect) -> ImageBitmap? {
        let d = view.scale, whole = view.rootNode.frame.size
        let width = Int((whole.width * d).rounded()), height = Int((whole.height * d).rounded())
        sc_player_window(player, Float(width), Float(d))
        let words = view.untold
        view.untold = []
        if !words.isEmpty { sc_play(player, words, Int32(words.count)) }
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        guard bytes.withUnsafeMutableBufferPointer({ sc_render_rgba(player, Int32(width), Int32(height), $0.baseAddress) }) else { return nil }
        let left = max(0, Int((rect.minX * d).rounded())), top = max(0, Int((rect.minY * d).rounded()))
        let right = min(width, Int((rect.maxX * d).rounded())), bottom = min(height, Int((rect.maxY * d).rounded()))
        guard right > left, bottom > top else { return nil }
        var part: [UInt8] = []
        part.reserveCapacity((right - left) * (bottom - top) * 4)
        for y in top..<bottom { part += bytes[(y * width + left) * 4..<(y * width + right) * 4] }
        let id = part.withUnsafeBytes { AndroidBitmaps.fromBytes($0, Int32(right - left), Int32(bottom - top), false, true, false) }
        return id == 0 ? nil : ImageBitmap(id: id, width: Int32(right - left), height: Int32(bottom - top), look: 8, density: d)
    }
}
#else
final class TestPicture {}
#endif
#endif
