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
// Modified for SwiftMultiplatform: what ComposeView.android.kt keeps of the frame list, as text. The words are those of Recorder.android.swift.
#if os(Linux)
import SwiftMultiplatformFoundation

/// Keeps the layers between frames and writes them out. Ids are left out, so the text is the same from run to run.
final class HeadlessFrame {
    private struct Layer { var x: Float = 0, y: Float = 0, w: Float = 0, h: Float = 0, tx: Float = 0, ty: Float = 0, sx: Float = 1, sy: Float = 1, turn: Float = 0, alpha: Float = 1; var clips = false; var mask: [Float]?, outline: [Float]?; var commands: [Int32] = [] }
    /// The bounds of the free-form outline that comes ahead of its layer.
    private var free: [Float]?
    private var layers: [Int32: Layer] = [:], roots: [Int32] = []

    private static func f(_ v: Int32) -> Float { Float(bitPattern: UInt32(bitPattern: v)) }
    /// Left, top, right, bottom of a path's points.
    private static func bounds(_ p: [Int32]) -> [Float] {
        var i = 0, out: [Float] = [.infinity, .infinity, -.infinity, -.infinity]
        func point(_ at: Int) { out = [min(out[0], f(p[at])), min(out[1], f(p[at + 1])), max(out[2], f(p[at])), max(out[3], f(p[at + 1]))] }
        while i < p.count {
            switch p[i] {
            case 0, 1: point(i + 1); i += 3
            case 2: point(i + 1); point(i + 3); i += 5
            case 3: point(i + 1); point(i + 3); point(i + 5); i += 7
            case 5: point(i + 1); point(i + 3); i += 9
            default: i += 1
            }
        }
        return out
    }

    func take(_ w: [Int32]) {
        var i = 0
        while i < w.count {
            let f = { (k: Int) in Self.f(w[i + k]) }
            switch w[i] {
            case Op.props:
                var l = layers[w[i + 1]] ?? Layer()
                l.x = f(2); l.y = f(3); l.w = f(4); l.h = f(5); l.tx = f(6); l.ty = f(7); l.sx = f(8); l.sy = f(9); l.turn = f(10); l.alpha = f(13); l.clips = f(14) >= 0 || f(14) == -4
                l.mask = f(14) == -4 ? [f(16), f(17), f(18), f(19)] : nil
                l.outline = free; free = nil
                layers[w[i + 1]] = l; i += 22
            case Op.record:
                let n = Int(w[i + 2])
                layers[w[i + 1], default: Layer()].commands = Array(w[(i + 3)..<(i + 3 + n)]); i += 3 + n
            case Op.viewFrame: i += 6
            case Op.freeLayer: layers[w[i + 1]] = nil; i += 2
            case Op.freeText: HeadlessText.paragraphs[w[i + 1]] = nil; i += 2
            case Op.freePicture: i += 2
            case Op.outline: let n = Int(w[i + 1]); free = Self.bounds(Array(w[(i + 2)..<(i + 2 + n)])); i += 2 + n
            case Op.effect: i += 3 + Int(w[i + 2])
            case Op.depth: i += 13
            case Op.freeShader, Op.freeMesh: i += 2
            case Op.roots: let n = Int(w[i + 1]); roots = Array(w[(i + 2)..<(i + 2 + n)]); i += 2 + n
            default: preconditionFailure("frame word \(w[i]) at \(i)")
            }
        }
    }

    func dump() -> (text: String, texts: [(string: String, x: Double, y: Double)]) {
        var out = "", texts: [(string: String, x: Double, y: Double)] = []
        func num(_ v: Float) -> String { v == v.rounded() && abs(v) < 1e9 ? String(Int(v)) : String((v * 100).rounded() / 100) }
        func color(_ v: Int32) -> String { let s = String(UInt32(bitPattern: v), radix: 16); return "#" + String(repeating: "0", count: 8 - s.count) + s }
        func layer(_ id: Int32, _ depth: Int, _ ox: Float, _ oy: Float) {
            guard let l = layers[id] else { return }
            var line = String(repeating: "  ", count: depth) + "layer \(num(l.x)),\(num(l.y)) \(num(l.w))x\(num(l.h))"
            if l.tx != 0 || l.ty != 0 { line += " moved \(num(l.tx)),\(num(l.ty))" }
            if l.sx != 1 || l.sy != 1 { line += " scaled \(num(l.sx)),\(num(l.sy))" }
            if l.turn != 0 { line += " turned \(num(l.turn))" }
            if l.alpha != 1 { line += " alpha \(num(l.alpha))" }
            if l.clips { line += " clips" }
            if let m = l.mask { line += " mask \(m.map(num).joined(separator: ","))" }
            if let m = l.outline { line += " outline \(m.map(num).joined(separator: ","))" }
            out += line + "\n"
            commands(l.commands, depth + 1, ox + l.x + l.tx, oy + l.y + l.ty)
        }
        func commands(_ c: [Int32], _ depth: Int, _ ox: Float, _ oy: Float) {
            var i = 0, depth = depth, origins = [(ox, oy)]
            func put(_ s: String) { out += String(repeating: "  ", count: depth) + s + "\n" }
            while i < c.count {
                let f = { (k: Int) in Self.f(c[i + k]) }
                let at = origins[origins.count - 1]
                switch c[i] {
                case Op.rect:
                    put("rect \(num(f(1))),\(num(f(2))) \(num(f(3))),\(num(f(4)))" + (f(5) > 0 ? " radius \(num(f(5)))" : "") + (f(6) > 0 ? " stroke \(num(f(6)))" : "") + " \(color(c[i + 8]))"); i += 9
                case Op.layer: layer(c[i + 1], depth, at.0, at.1); i += 2
                case Op.view: put("view \(num(f(2))),\(num(f(3)))"); i += 4
                case Op.text:
                    let p = HeadlessText.paragraphs[c[i + 1]], s = p.map { String(decoding: $0.units, as: UTF16.self) } ?? "?"
                    put("text \(s.debugDescription) at \(num(f(2))),\(num(f(3))) \(color(c[i + 4]))")
                    if let p { texts.append((s, Double(at.0 + f(2) + p.width / 2), Double(at.1 + f(3) + (p.lines.last?.bottom ?? 0) / 2))) }
                    i += 5
                case Op.save:
                    let scaled = f(1) != 1 || f(2) != 0 || f(3) != 0 || f(4) != 1
                    put("save" + (scaled ? " matrix \((1...4).map { num(f($0)) }.joined(separator: ","))" : "") + (f(5) != 0 || f(6) != 0 ? " moved \(num(f(5))),\(num(f(6)))" : "")
                        + (c[i + 7] != 0 ? " clip \(num(f(8))),\(num(f(9))) \(num(f(10))),\(num(f(11)))" : ""))
                    origins.append((at.0 + f(5), at.1 + f(6))); depth += 1; i += 12
                case Op.restore: if origins.count > 1 { origins.removeLast() }; depth -= 1; put("restore"); i += 1
                case Op.path:
                    let n = Int(c[i + 7])
                    put("path \(color(c[i + 1]))" + (f(2) >= 0 ? " stroke \(num(f(2)))" : "") + " at \(num(f(5))),\(num(f(6))) \(n) words"); i += 8 + n
                case Op.clipPath: put("clipPath \(c[i + 2]) words" + (c[i + 1] != 0 ? " outside" : "")); origins.append(at); depth += 1; i += 3 + Int(c[i + 2])
                case Op.saveLayer: put("saveLayer alpha \(num(f(1)))"); origins.append(at); depth += 1; i += 3
                case Op.gradient: put("gradient kind \(c[i + 1]) \(c[i + 3]) stops"); i += 8 + (c[i + 1] & 16 != 0 ? 6 : 2) * Int(c[i + 3])
                case Op.ripple: put("ripple \(c[i + 2])x\(c[i + 3]) at \(num(f(6))),\(num(f(7))) \(color(c[i + 5]))"); i += 8
                case Op.arc: put("arc \(num(f(5))),\(num(f(6))) \(num(f(7))),\(num(f(8))) from \(num(f(9))) by \(num(f(10))) \(color(c[i + 1]))"); i += 11
                case Op.picture:
                    let n = Int(c[i + 10])
                    put("picture \(c[i + 2])x\(c[i + 3]) at \(num(f(5))),\(num(f(6)))" + (c[i + 8] != 0 ? " tint \(color(c[i + 9]))" : "")); i += 11 + n
                case Op.image: put("image \(num(f(6))),\(num(f(7))) \(num(f(8))),\(num(f(9)))"); i += 14 + Int(c[i + 13])
                case Op.blend: put("blend \(c[i + 1])"); i += 2
                case Op.antiAlias: put("antialias \(c[i + 1])"); i += 2
                case Op.project: put("save perspective \(num(f(18))),\(num(f(19)))"); origins.append(at); depth += 1; i += 23
                case Op.z: put("z \(c[i + 1])"); i += 2
                case Op.shaderMatrix: put("shader matrix"); i += 7
                case Op.runtimeShader: put("shader \(c[i + 2])"); i += 2 + Int(c[i + 1])
                case Op.haze, Op.hazeRim: put(c[i] == Op.haze ? "haze" : "hazeRim"); i += 2 + Int(c[i + 1])
                default: preconditionFailure("command \(c[i]) at \(i)")
                }
            }
        }
        for r in roots { layer(r, 0, 0, 0) }
        return (out, texts)
    }
}
#endif
