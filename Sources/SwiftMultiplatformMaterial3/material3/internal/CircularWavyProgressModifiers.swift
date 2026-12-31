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
// Modified for SwiftMultiplatform: translated to Swift. One node draws both kinds: without a `progress` it turns by itself.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

extension Modifier {
    __consuming func circularWavyProgressIndicator(_ style: WavyProgressStyle, progress: (() -> Float)?, amplitude: @escaping () -> Float) -> Modifier {
        then(CircularWavyProgressElement(style: style, progress: progress, amplitude: amplitude))
    }
}
private struct CircularWavyProgressElement: ModifierNodeElement {
    let style: WavyProgressStyle, progress: (() -> Float)?, amplitude: () -> Float
    static func == (a: Self, b: Self) -> Bool { false }
    func create() -> CircularWavyProgressNode { let n = CircularWavyProgressNode(style, amplitude); n.progress = progress; return n }
    func update(_ n: CircularWavyProgressNode) { n.progress = progress; n.set(style, amplitude) }
}

private final class CircularWavyProgressNode: WavyProgressNode, DrawModifierNode {
    var progress: (() -> Float)?
    private var globalRotation = Animatable<Float>(0, converter: .float), additionalRotation = Animatable<Float>(0, converter: .float)
    private var sweep = Animatable<Float>(CircularIndeterminateMinProgress, converter: .float)
    private let shapes = CircularShapes(), cache = CircularProgressDrawingCache()

    override func onAttach() {
        guard progress == nil else { return }
        // Attached again, it starts over: the targets are whole turns from nothing.
        globalRotation = Animatable<Float>(0, converter: .float); additionalRotation = Animatable<Float>(0, converter: .float)
        sweep = Animatable<Float>(CircularIndeterminateMinProgress, converter: .float)
        let a = globalRotation, b = additionalRotation, c = sweep
        coroutineScope.launch { await a.animateTo(1080, animationSpec: circularIndeterminateGlobalRotationAnimationSpec) }
        coroutineScope.launch { await b.animateTo(360, animationSpec: circularIndeterminateRotationAnimationSpec) }
        coroutineScope.launch { await c.animateTo(CircularIndeterminateMaxProgress, animationSpec: circularIndeterminateProgressAnimationSpec) }
    }

    func draw(_ d: ContentDrawScope) {
        // The indeterminate one takes a new amplitude at once; only a determinate one animates to it.
        let s = style, end = progress?() ?? sweep.value, amplitude = progress == nil ? CGFloat(min(max(amplitude(), 0), 1)) : currentAmplitude()
        shapes.update(d.size, s.wavelength, s.stroke.width)
        let motion = s.waveSpeed > 0
        let millis = motion && s.wavelength > 0 ? Int((s.wavelength / s.waveSpeed * 1000 * CGFloat(shapes.vertices)).rounded()) : 0
        cache.update(d.size, shapes, motion, CGFloat(end), amplitude, amplitude > 0 ? waveOffset(millis) : 0, s)
        d.rotate(progress == nil ? CGFloat(globalRotation.value + additionalRotation.value) + 90 : 0) {
            if s.trackColor.a > 0 { d.drawPath(cache.track, color: s.trackColor, style: .styled(s.trackStroke)) }
            if s.color.a > 0 { d.drawPath(cache.progress, color: s.color, style: .styled(s.stroke)) }
        }
    }
}

private final class CircularProgressDrawingCache {
    private var style: WavyProgressStyle?, size = CGSize.zero, amplitude: CGFloat = -1, motion = false, length: CGFloat = 0, centre = CGPoint.zero
    private let full = Path(), fullTrack = Path(), measure = PathMeasure(), trackMeasure = PathMeasure()
    let progress = Path(), track = Path()

    func update(_ size: CGSize, _ shapes: CircularShapes, _ motion: Bool, _ end: CGFloat, _ amplitude: CGFloat, _ offset: CGFloat, _ s: WavyProgressStyle) {
        if size != self.size || s != style || amplitude != self.amplitude || motion != self.motion {
            self.size = size; style = s; self.amplitude = amplitude; self.motion = motion
            func fit(_ p: Path) {
                p.transform(CGAffineTransform(scaleX: size.width - s.stroke.width, y: size.height - s.stroke.width))
                let b = p.getBounds()
                p.translate(CGPoint(x: size.width / 2 - b.midX, y: size.height / 2 - b.midY))
            }
            shapes.progressPath(amplitude, full, repeatPath: motion); fit(full)
            measure.setPath(full, forceClosed: true)
            length = motion ? measure.length / 2 : measure.length
            shapes.trackPath(fullTrack); fit(fullTrack)
            trackMeasure.setPath(fullTrack, forceClosed: true)
            let b = full.getBounds(); centre = CGPoint(x: b.midX, y: b.midY)
        }
        track.rewind(); progress.rewind()
        let stop = end * length, spacing = min(stop, s.strokeCapWidth(size)) * 2 + min(stop, s.gapSize)
        let shift = motion ? offset * length : 0
        measure.getSegment(shift, stop + shift, progress)
        if shift != 0 {
            // Turned back by as much as it moved, so that only the wave moves.
            progress.transform(CGAffineTransform(translationX: centre.x, y: centre.y).rotated(by: -offset * 2 * .pi).translatedBy(x: -centre.x, y: -centre.y))
        }
        let t = trackMeasure.length
        if t > 0 { trackMeasure.getSegment(end * t + spacing, t - spacing, track) }
    }
}

private final class CircularShapes {
    private var size: CGSize?, wavelength: CGFloat = -1, circle: RoundedPolygon?, star: RoundedPolygon?, morph: Morph?
    private(set) var vertices = -1

    func update(_ size: CGSize, _ wavelength: CGFloat, _ strokeWidth: CGFloat) {
        precondition(wavelength > 0, "Wavelength should be greater than zero")
        if size == self.size, wavelength == self.wavelength { return }
        self.size = size; self.wavelength = wavelength
        let r = min(size.width, size.height) / 2 - strokeWidth / 2, n = max(5, Int((2 * .pi * r / wavelength).rounded()))
        guard n != vertices else { return }
        vertices = n; morph = nil
        circle = RoundedPolygon.circle(numVertices: n).normalized()
        star = RoundedPolygon.star(numVerticesPerRadius: n, innerRadius: 0.75, rounding: CornerRounding(radius: 0.35, smoothing: 0.4), innerRounding: CornerRounding(radius: 0.5)).normalized()
    }
    func trackPath(_ p: Path) { circle?.toPath(p) }
    func progressPath(_ amplitude: CGFloat, _ p: Path, repeatPath: Bool) {
        guard let circle, let star else { return }
        if morph == nil, amplitude == 0 || amplitude == 1 { (amplitude == 1 ? star : circle).toPath(p, repeatPath: repeatPath); return }
        if morph == nil { morph = Morph(circle, star) }
        morph!.toPath(Float(amplitude), p, repeatPath: repeatPath, pivotX: 0.5, pivotY: 0.5)
    }
}
#endif
