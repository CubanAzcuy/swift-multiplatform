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
// Modified for SwiftMultiplatform: translated to Swift. One node draws both kinds: `fractions` gives a start and an end for each line.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

struct WavyProgressStyle: Equatable {
    var color, trackColor: Color, stroke, trackStroke: StrokeStyle, gapSize, wavelength, waveSpeed: CGFloat
    func strokeCapWidth(_ size: CGSize) -> CGFloat {
        (stroke.cap == .butt && trackStroke.cap == .butt) || size.height > size.width ? 0 : max(stroke.width / 2, trackStroke.width / 2)
    }
}

/// What the straight and the round one share: the wave's movement and the changes of its height.
class WavyProgressNode: ModifierNode {
    var style: WavyProgressStyle, amplitude: () -> Float
    private let offset = Animatable<Float>(0, converter: .float)
    private var moving: Task<Void, Never>?, movingMillis = 0, height: Animatable<Float>?, changing: Task<Void, Never>?
    init(_ s: WavyProgressStyle, _ a: @escaping () -> Float) { style = s; amplitude = a }
    override func onDetach() { moving?.cancel(); moving = nil; changing?.cancel(); changing = nil; height = nil }

    func set(_ s: WavyProgressStyle, _ a: @escaping () -> Float) { amplitude = a; style = s; invalidateDraw() }

    /// While drawing: moves the wave by itself, once round in this many milliseconds. 0 stops it.
    func waveOffset(_ millis: Int) -> CGFloat {
        if millis != movingMillis || (millis > 0 && moving == nil) {
            moving?.cancel(); moving = nil; movingMillis = millis
            let offset = offset, start = offset.asState.untrackedValue.truncatingRemainder(dividingBy: 1)
            if millis > 0, isAttached {
                moving = coroutineScope.launch {
                    offset.snapTo(start)
                    await offset.animateTo(start + 1, animationSpec: .infiniteRepeatable(.tween(durationMillis: max(millis, 50), easing: LinearEasing)))
                }
            }
        }
        return millis > 0 ? CGFloat(offset.value.truncatingRemainder(dividingBy: 1)) : 0
    }

    /// While drawing: the wave's height now, on its way to what `amplitude` asks for.
    func currentAmplitude() -> CGFloat {
        let target = min(max(amplitude(), 0), 1)
        guard let height else { let h = Animatable<Float>(target, converter: .float); height = h; return CGFloat(h.value) }
        if height.targetValue != target, isAttached, changing == nil {
            changing = coroutineScope.launch { [weak self] in
                await height.animateTo(target, animationSpec: height.asState.untrackedValue < target ? IncreasingAmplitudeAnimationSpec : DecreasingAmplitudeAnimationSpec)
                self?.changing = nil
                self?.invalidateDraw()        // the target may have changed again meanwhile
            }
        }
        return CGFloat(height.value)
    }
}

extension Modifier {
    __consuming func linearWavyProgressIndicator(_ style: WavyProgressStyle, fractions: @escaping () -> [Float], amplitude: @escaping () -> Float, stopSize: CGFloat?) -> Modifier {
        then(LinearWavyProgressElement(style: style, fractions: fractions, amplitude: amplitude, stopSize: stopSize))
    }
}
private struct LinearWavyProgressElement: ModifierNodeElement {
    let style: WavyProgressStyle, fractions: () -> [Float], amplitude: () -> Float, stopSize: CGFloat?
    static func == (a: Self, b: Self) -> Bool { false }
    func create() -> LinearWavyProgressNode { let n = LinearWavyProgressNode(style, amplitude); n.fractions = fractions; n.stopSize = stopSize; return n }
    func update(_ n: LinearWavyProgressNode) { n.fractions = fractions; n.stopSize = stopSize; n.set(style, amplitude) }
}

private final class LinearWavyProgressNode: WavyProgressNode, DrawModifierNode {
    var fractions: () -> [Float] = { [] }, stopSize: CGFloat?
    private let cache = LinearProgressDrawingCache()

    func draw(_ d: ContentDrawScope) {
        let f = fractions(), amplitude = currentAmplitude(), s = style
        let millis = s.waveSpeed > 0 && s.wavelength > 0 ? Int((s.wavelength / s.waveSpeed * 1000).rounded()) : 0
        cache.update(d.size, f, amplitude, amplitude > 0 ? waveOffset(millis) : 0, s)
        d.rotate(layoutDirection == .ltr ? 0 : 180) {
            d.drawPath(cache.track, color: s.trackColor, style: .styled(s.trackStroke))
            for p in cache.progress { d.drawPath(p, color: s.color, style: .styled(s.stroke)) }
            if let stopSize { drawStop(d, CGFloat(f[1]), stopSize, s) }
        }
    }

    private func drawStop(_ d: DrawScope, _ progressEnd: CGFloat, _ maxStop: CGFloat, _ s: WavyProgressStyle) {
        var stop = min(s.trackStroke.width, maxStop)
        var x = d.size.width - stop - (stop == s.trackStroke.width ? 0 : s.trackStroke.width / 4)
        let progressX = d.size.width * progressEnd + s.strokeCapWidth(d.size)
        if x <= progressX { stop = max(0, stop - (progressX - x)); x = progressX }
        guard stop > 0 else { return }
        if s.trackStroke.cap == .round { d.drawCircle(s.color, radius: stop / 2, center: CGPoint(x: x + stop / 2, y: d.size.height / 2)) }
        else { d.drawRect(s.color, topLeft: CGPoint(x: x, y: (d.size.height - stop) / 2), size: CGSize(width: stop, height: stop)) }
    }
}

private final class LinearProgressDrawingCache {
    private var style: WavyProgressStyle?, size = CGSize.zero, wavy: Bool?, scale: CGFloat = 1
    private let full = Path(), measure = PathMeasure()
    private(set) var progress: [Path] = []
    let track = Path()

    func update(_ size: CGSize, _ f: [Float], _ amplitude: CGFloat, _ offset: CGFloat, _ s: WavyProgressStyle) {
        while progress.count < f.count / 2 { progress.append(Path()) }
        if size != self.size || s != style || wavy != (amplitude != 0) {
            self.size = size; style = s; wavy = amplitude != 0
            full.rewind(); full.moveTo(0, 0)
            if amplitude == 0 { full.lineTo(size.width, 0) }
            else {
                // Two waves more than fit, to move them.
                let half = s.wavelength / 2
                var x = half, controlX = half / 2, controlY = size.height - s.stroke.width
                while x <= size.width + s.wavelength * 2 { full.quadraticTo(controlX, controlY, x, 0); x += half; controlX += half; controlY *= -1 }
            }
            full.translate(CGPoint(x: 0, y: size.height / 2))
            measure.setPath(full, forceClosed: false)
            scale = measure.length / (full.getBounds().width + 0.00000001)
        }
        let width = size.width, middle = size.height / 2, cap = s.strokeCapWidth(size)
        var gap = s.gapSize, visible = false, trackEnd = width - cap
        track.rewind(); track.moveTo(trackEnd, middle)
        for i in 0..<f.count / 2 {
            progress[i].rewind()
            let tail = CGFloat(f[i * 2]) * width, head = CGFloat(f[i * 2 + 1]) * width
            if i == 0 { gap = head < cap ? 0 : min(head - cap, s.gapSize); visible = head >= cap }
            let barHead = min(max(head, cap), width - cap), barTail = min(max(tail, cap), width - cap)
            if f[i * 2 + 1] != f[i * 2] {
                let shift = amplitude != 0 ? offset * s.wavelength : 0
                measure.getSegment((barTail + shift) * scale, (barHead + shift) * scale, progress[i])
                progress[i].transform(CGAffineTransform(a: 1, b: 0, c: 0, d: amplitude, tx: -shift, ty: (1 - amplitude) * middle))
            }
            let spacing = visible ? gap + cap * 2 : gap
            if trackEnd > barHead + spacing { track.lineTo(max(cap, barHead + spacing), middle) }
            if head > tail { trackEnd = max(cap, barTail - spacing); track.moveTo(trackEnd, middle) }
        }
        if trackEnd > cap { track.lineTo(cap, middle) }
    }
}
#endif
