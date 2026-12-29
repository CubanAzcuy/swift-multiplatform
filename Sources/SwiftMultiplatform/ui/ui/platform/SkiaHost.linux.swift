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
// Modified for SwiftMultiplatform: stands in for ComposeView.jni.android.swift on Linux. The same questions, answered by the Skia player.
#if os(Linux) && canImport(SwiftMultiplatformSkia)
import SwiftMultiplatformFoundation
import SwiftMultiplatformSkia
import Dispatch
import SwiftMultiplatformRuntime

/// libdispatch's own way to run what waits on the main queue, as on Android.
@_silgen_name("_dispatch_main_queue_callback_4CF") private func drainMainQueue(_ msg: UnsafeMutableRawPointer?)

/// What one frame of a `SkiaHost` cost.
public struct SkiaFrame {
    public var drawn = false
    public var recomposeMs = 0.0, layoutMs = 0.0, recordMs = 0.0
    public var recomposed = 0, layersRecorded = 0
}

/// A ComposeView that is drawn with Skia into pictures, without a window. `width` and `height` are dp.
/// Call it from the main thread, outside of any main queue block.
@MainActor
public final class SkiaHost {
    /// The view that is drawn, for what has no call here (Back, keys, fingers).
    public let view: ComposeView
    private var size: (width: Double, height: Double)
    private var pixels: (width: Int32, height: Int32) { (Int32((size.width * density).rounded()), Int32((size.height * density).rounded())) }
    private var density: Double
    private var night = false
    private var now: Int64 = 1000
    private let player = sc_player_new()

    public init(width: Double, height: Double, density: Double, content: @escaping () -> Void) {
        SkiaPlayer.connect()
        PointerTimeoutClock.setVirtual(1)
        self.density = density
        size = (width, height)
        view = ComposeView(AndroidWindow(width: width, height: height, density: density, fontScale: 1), saved: [], content: content)
        // `delay` waits for the hand clock too.
        view.recomposer.frameClock.isVirtual = true
        view.recomposer.frameClock.virtualNanos = { [unowned self] in now * 1_000_000 }
        sc_player_window(player, Float(pixels.width), Float(density))
        view.moveLifecycle(3)
    }
    /// Draws frames of 16 ms for `ms`, the clock moved by hand.
    public func advance(_ ms: Int64) {
        for _ in 0..<(ms + 15) / 16 {
            now += 16
            PointerTimeoutClock.advance(to: Double(now) / 1000)
            for _ in 0..<4 { drainMainQueue(nil); usleep(250) }
            if let words = view.frame(nanos: now * 1_000_000) { sc_play(player, words, Int32(words.count)) }
        }
    }
    /// The window takes another size, in dp, or another density. The next frame shows it.
    public func resize(width: Double, height: Double, density: Double? = nil) {
        size = (width, height)
        self.density = density ?? self.density
        update()
    }
    /// The system's dark theme on or off.
    public var isNight: Bool {
        get { night }
        set { night = newValue; update() }
    }
    private func update() {
        var window = AndroidWindow(width: size.width, height: size.height, density: density, fontScale: 1)
        window.isNight = night
        sc_player_window(player, Float(pixels.width), Float(density))
        view.update(window)
    }
    /// One frame of 16 ms, with what it cost.
    @discardableResult public func frame() -> SkiaFrame {
        now += 16
        PointerTimeoutClock.advance(to: Double(now) / 1000)
        for _ in 0..<4 { drainMainQueue(nil); usleep(250) }
        let bodies = Composer.recomposedBodies
        var out = SkiaFrame()
        if let words = view.frame(nanos: now * 1_000_000) { sc_play(player, words, Int32(words.count)); out.drawn = true; out.layersRecorded = view.recordedLayers }
        out.recomposeMs = view.recomposeMs; out.layoutMs = view.layoutMs; out.recordMs = view.recordMs
        out.recomposed = Composer.recomposedBodies &- bodies
        return out
    }
    /// A finger down and up again at a point in pixels, with a frame between.
    public func tap(x: Double, y: Double) {
        let finger = AndroidFinger(id: 1, x: Float(x), y: Float(y), pressure: 1, type: .touch)
        view.touch(.down, changed: 1, [finger], uptimeMs: now)
        advance(32)
        view.touch(.up, changed: 1, [finger], uptimeMs: now)
        advance(16)
    }
    /// A finger that goes from one point to another in pixels, rests there and leaves: scrolls without a fling.
    public func drag(fromX: Double, fromY: Double, toX: Double, toY: Double) {
        func finger(_ t: Double) -> [AndroidFinger] {
            [AndroidFinger(id: 1, x: Float(fromX + (toX - fromX) * t), y: Float(fromY + (toY - fromY) * t), pressure: 1, type: .touch)]
        }
        view.touch(.down, changed: 1, finger(0), uptimeMs: now)
        for i in 1...20 { view.touch(.move, changed: 1, finger(min(Double(i) / 10, 1)), uptimeMs: now); frame() }
        view.touch(.up, changed: 1, finger(1), uptimeMs: now)
        advance(500)
    }
    /// What `save` writes, as red, green, blue, alpha bytes, with the picture's size in pixels.
    public func rgba() -> (bytes: [UInt8], width: Int, height: Int) {
        let (w, h) = (Int(pixels.width), Int(pixels.height))
        var out = [UInt8](repeating: 0, count: w * h * 4)
        _ = out.withUnsafeMutableBufferPointer { sc_render_rgba(player, Int32(w), Int32(h), $0.baseAddress) }
        return (out, w, h)
    }
    /// The texts that can be seen, each with the part of the picture it takes, in pixels, and whether it is enabled. A text in a
    /// layer with no alpha, or under an opaque background drawn after it, is not seen.
    public func texts() -> [(text: String, frame: CGRect, enabled: Bool)] {
        var out: [(text: String, frame: CGRect, enabled: Bool)] = []
        let all = CGRect(x: 0, y: 0, width: size.width, height: size.height)
        func place(_ rect: CGRect, _ steps: [SemanticsStep]) -> CGRect {
            var r = rect
            for step in steps.reversed() {
                switch step {
                case .clip(let c): r = r.intersection(c)
                case .transform(let m): r = r.applying(m)
                }
            }
            return r.intersection(all)
        }
        func walk(_ node: LayoutNode, _ steps: [SemanticsStep], _ enabled: Bool) {
            var alpha: CGFloat = 1
            for (k, e) in node.modifier.elements.enumerated() {
                if case .graphicsLayer(let p) = e { alpha *= p.alpha }
                if case .graphicsLayerBlock = e, let p = node.slots[k]?.layer?.resolvedProps() { alpha *= p.alpha }
            }
            if alpha < 0.05 { return }      // what isn't drawn hides nothing
            for (k, e) in node.modifier.elements.enumerated() {
                if case let .background(brush, _) = e, brush.kind == .solid, brush.start.alpha >= 1 {
                    let cover = place(node.elementRect(k), steps + SemanticsGeometry.steps(node, before: k))
                    out.removeAll { let hidden = cover.intersection($0.frame); return !hidden.isNull && hidden.width * hidden.height > $0.frame.width * $0.frame.height / 2 }
                }
            }
            let enabled = enabled && node.ownSemantics()?.isDisabled != true
            let inner = steps + SemanticsGeometry.steps(node)
            if case .text = node.kind, let t = node.text {
                let r = place(node.elementRect(node.modifier.elements.count), inner)
                if !r.isNull && r.width >= 1 && r.height >= 1 { out.append((t.string, r, enabled)) }
            }
            for child in node.drawOrder { walk(child, inner, enabled) }
        }
        walk(view.rootNode, [], true)
        for overlay in view.overlayNodes { walk(overlay, [], true) }
        return out.map { ($0.text, CGRect(x: $0.frame.minX * density, y: $0.frame.minY * density, width: $0.frame.width * density, height: $0.frame.height * density), $0.enabled) }
    }
    public func save(png path: String) -> Bool { sc_render_png(player, pixels.width, pixels.height, path) }
    /// ARGB, pixels.
    func pixel(_ x: Int, _ y: Int) -> UInt32 { sc_render_pixel(player, pixels.width, pixels.height, Int32(x), Int32(y)) }
    /// Every pixel, row by row, drawn once.
    func allPixels() -> [UInt32] {
        var out = [UInt32](repeating: 0, count: Int(pixels.width) * Int(pixels.height))
        sc_render_pixels(player, pixels.width, pixels.height, &out)
        return out
    }
    private var closed = false
    public func close() {
        guard !closed else { return }
        closed = true
        view.dispose(); sc_player_free(player); PointerTimeoutClock.setVirtual(nil)
    }
}

enum SkiaPlayer {
    static func connect() {
        sc_glass_shaders(GlassShaders.fused, GlassShaders.rim)
        measureText = measure
        queryText = { id, what, a, x in sc_text_query(id, what.rawValue, a, x) }
        querySelection = { id, start, end in
            var out = [Float](repeating: 0, count: 3 * 512)
            let n = sc_text_selection(id, start, end, &out, 512)
            return (0..<Int(n)).map { (Int(out[$0 * 3]), out[$0 * 3 + 1], out[$0 * 3 + 2]) }
        }
        androidPathOp = { a, b, op, tolerance in
            var out = [Float](repeating: 0, count: 4096)
            func run() -> Int32 { sc_path_op(a, Int32(a.count), b, Int32(b.count), op, tolerance, &out, Int32(out.count)) }
            var n = run()
            if n > out.count { out = [Float](repeating: 0, count: Int(n)); n = run() }
            return n < 0 ? nil : Array(out[0..<Int(n)])
        }
        androidDrawIntoBitmap = { id, words in sc_image_draw(id, words, Int32(words.count)) }
        AndroidBitmaps.create = { w, h, config, alpha, pixels in
            pixels.map { p in p.withUnsafeBufferPointer { sc_image_create(w, h, config, alpha, $0.baseAddress) } } ?? sc_image_create(w, h, config, alpha, nil)
        }
        AndroidBitmaps.fromBytes = { b, w, h, f16, alpha, p3 in sc_image_from_bytes(b.baseAddress, w, h, f16, alpha, p3) }
        AndroidBitmaps.read = { id, x, y, w, h in
            var out = [Int32](repeating: 0, count: Int(w * h))
            sc_image_read(id, x, y, w, h, &out)
            return out
        }
        AndroidBitmaps.free = { sc_image_free($0) }
        AndroidBitmaps.decodeNow = { data in
            var out = [Int32](repeating: 0, count: 3)
            let id = data.withUnsafeBufferPointer { sc_image_decode($0.baseAddress, Int32($0.count), nil, 0, 0, 0, &out) }
            return id == 0 ? [] : [id, out[0], out[1], out[2]]
        }
        AndroidBitmaps.decode = { request, bytes, uri, width, height, fit in
            // Away from the main thread, as Android: a large picture would stop the frame.
            DispatchQueue.global(qos: .userInitiated).async {
                var out = [Int32](repeating: 0, count: 3)
                let id = bytes.map { b in b.withUnsafeBufferPointer { sc_image_decode($0.baseAddress, Int32($0.count), nil, width, height, fit, &out) } }
                    ?? sc_image_decode(nil, 0, uri.map { $0.hasPrefix("file://") ? String($0.dropFirst(7)) : $0 }, width, height, fit, &out)
                let size = out
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { AndroidBitmaps.decoded(request, id == 0 ? nil : ImageBitmap(id: id, width: size[0], height: size[1], look: size[2])) }
                }
            }
        }
    }
    private static func face(_ code: Int32) { if code >= 3, let spec = FontFaces.spec(Int(code)) { sc_font_face(code, String(spec.prefix { $0 != "\n" })) } }
    private static func measure(_ s: String, _ size: Float, _ weight: Int32, _ italic: Bool, _ width: Int32, _ maxLines: Int32, _ ellipsis: Bool,
                                _ code: Int32, _ spans: [Int32], _ look: ParagraphLook) -> MeasuredText {
        let scale = look.fontScale > 0 ? look.fontScale : Float(TextLayouter.shared.fontScale)
        face(code)
        for i in stride(from: 8, to: spans.count, by: 9) { face(spans[i]) }
        let text = Array(s.utf16)
        let id = sc_text_measure(text, Int32(text.count), size * scale, weight, italic, width, maxLines, ellipsis, code, spans, Int32(spans.count / 9),
                                 Int32(look.minWidth), look.bits & 16 != 0 ? look.letterSpacing : look.letterSpacing * scale, look.lineHeight * scale, Int32(look.bits), scale,
                                 look.extra, Int32(look.extra.count))
        var widest: Float = 0, cut = false, out = [Float](repeating: 0, count: 8 * 64)
        var n = sc_text_lines(id, &widest, &cut, &out, 64)
        if n > 64 { out = [Float](repeating: 0, count: 8 * Int(n)); n = sc_text_lines(id, &widest, &cut, &out, n) }
        let lines = (0..<Int(n)).map { i in
            let o = i * 8
            return (left: out[o], width: out[o + 1], top: out[o + 2], baseline: out[o + 3], bottom: out[o + 4], start: Int(out[o + 5]), end: Int(out[o + 6]))
        }
        var measured = MeasuredText(id: id, width: widest, lines: lines, exceeded: cut)
        measured.flags = (0..<Int(n)).map { Int32(out[$0 * 8 + 7]) }
        if !look.extra.isEmpty {
            var places = [Float](repeating: 0, count: 5 * 64)
            var count = sc_text_placeholders(id, &places, 64)
            if count > 64 { places = [Float](repeating: 0, count: 5 * Int(count)); count = sc_text_placeholders(id, &places, count) }
            measured.placeholders = (0..<Int(count)).map { i in
                let o = i * 5
                return places[o] == 0 ? nil : CGRect(x: CGFloat(places[o + 1]), y: CGFloat(places[o + 2]),
                                                     width: CGFloat(places[o + 3] - places[o + 1]), height: CGFloat(places[o + 4] - places[o + 2]))
            }
        }
        return measured
    }
}
#endif
