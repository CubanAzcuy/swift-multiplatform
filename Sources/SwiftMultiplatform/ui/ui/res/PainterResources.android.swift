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
// Modified for SwiftMultiplatform: translated to Swift. A drawable goes by its name, as R.drawable is Kotlin's.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Compose's `painterResource`: a picture (PNG, JPEG, WebP) or a vector drawable in the app's `res/drawable` folders, by its name
/// without the ending. `android:drawable/name` finds one of Android's own.
public func painterResource(_ name: String, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Painter {
    let r = rememberResource(name, file: file, line: line, column: column)
    if let v = r.vector { return rememberVectorPainter(v, file: file, line: line, column: column) }
    return remember(ObjectIdentifier(r), file: file, line: line, column: column) { r.image.map { BitmapPainter($0) } ?? ColorPainter(.clear) as Painter }
}

/// The picture of this name, kept while the configuration stays (Compose's `imageResource`).
public func imageResource(_ name: String, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> ImageBitmap? {
    rememberResource(name, file: file, line: line, column: column).image
}

/// Drawables can differ in the dark, by density, language, size and more: another configuration reads them anew.
func rememberResource(_ name: String, file: StaticString, line: UInt, column: UInt) -> AndroidResource {
    let c = LocalConfiguration.current, d = LocalDensity.current.density
    let r = ImageVectorCache.generation(c, d)
    return remember(name, r, file: file, line: line, column: column) { ImageVectorCache.resource(name, r) }
}

/// Compose's ImageVectorCache: a vector is read once, and every place that draws it shares it.
enum ImageVectorCache {
    // One number for each pair of configuration and density, the last few: two densities in one composition keep theirs.
    nonisolated(unsafe) private static var seen: [(c: Configuration, d: CGFloat, generation: Int)] = [], vectors: [String: AndroidResource] = [:]
    nonisolated(unsafe) private static var last = 0
    /// Counts the configurations seen: another number, and what was read before is out of date.
    static func generation(_ c: Configuration, _ d: CGFloat) -> Int {
        if let s = seen.first(where: { $0.c == c && $0.d == d }) { return s.generation }
        last += 1
        seen.append((c, d, last))
        if seen.count > 4 { seen.removeFirst(); vectors = [:] }
        return last
    }
    static func clear() { vectors = [:] }
    static func resource(_ name: String, _ generation: Int) -> AndroidResource {
        let key = "\(generation)/\(name)"
        if let r = vectors[key] { return r }
        // A picture is decoded here, on the main thread, as Compose's painterResource does.
        let r = trace("painterResource:\(name)") { AndroidResource(name) }
        if r.vector != nil { vectors[key] = r }
        return r
    }
}

/// `Color(0xRRGGBB)` takes a number without transparency for opaque; Android's are always 0xAARRGGBB.
package func androidColor(_ v: Int32) -> Color {
    let c = UInt32(bitPattern: v)
    return Color(Float(c >> 16 & 255) / 255, Float(c >> 8 & 255) / 255, Float(c & 255) / 255, Float(c >> 24) / 255)
}

/// android:tintMode
private func tintMode(_ l: [String]) -> BlendMode {
    switch l.count > 7 ? Int(l[7]) ?? -1 : -1 { case 3: return .srcOver; case 9: return .srcAtop; case 14: return .modulate; case 15: return .screen; case 16: return .plus; default: return .srcIn }
}

/// "g", type, tile mode, two points (radial: centre and radius), then offset and colour of each stop.
private func gradientBrush(_ s: String) -> Brush? {
    let w = s.split(separator: " ").dropFirst().map(String.init)
    guard w.count >= 10 else { return nil }
    func f(_ i: Int) -> Float { Float(w[i]) ?? 0 }
    let stops = stride(from: 6, to: w.count - 1, by: 2).map { ColorStop(f($0), androidColor(Int32(w[$0 + 1]) ?? 0)) }
    let kind: Brush.Kind = w[0] == "1" ? .radial : w[0] == "2" ? .sweep : .linear
    var b = Brush(kind: kind, start: stops.first!.color, end: stops.last!.color, from: SIMD2(f(2), f(3)), to: SIMD2(f(4), f(5)),
                  stops: stops, tileMode: TileMode(rawValue: Int(f(1))) ?? .clamp)
    b.absolute = true
    return b
}

/// What Android has under a name.
final class AndroidResource {
    var image: ImageBitmap?, vector: ImageVector?, targets: [AnimatedVectorTarget] = []
    init(_ name: String) {
        let lines = AndroidBitmaps.resource(name).split(separator: "\n", omittingEmptySubsequences: false).map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) }
        guard let first = lines.first, first.count > 1 else { return }
        func f(_ l: [String], _ i: Int) -> CGFloat { CGFloat(Float(l[i]) ?? 0) }
        func brush(_ s: String) -> Brush? {
            if s.hasPrefix("g ") { return gradientBrush(s) }
            return s.isEmpty ? nil : Int32(s).map { .solid(androidColor($0)) }
        }
        if first[0] == "image" {
            let n = first.dropFirst().compactMap { Int32($0) }
            image = ImageBitmap(id: n[0], width: n[1], height: n[2], look: n[3]); return
        }
        let tint = Int32(first[5]).map { androidColor($0) }
        let b = ImageVector.Builder(name: name, defaultWidth: f(first, 1), defaultHeight: f(first, 2), viewportWidth: f(first, 3), viewportHeight: f(first, 4), tintColor: tint, tintBlendMode: tintMode(first), autoMirror: first[6] == "true")
        for l in lines.dropFirst() {
            switch l[0] {
            case "group": b.addGroup(name: l[1], rotate: f(l, 2), pivotX: f(l, 3), pivotY: f(l, 4), scaleX: f(l, 5), scaleY: f(l, 6), translationX: f(l, 7), translationY: f(l, 8), clipPathData: addPathNodes(l[9]))
            case "end": b.clearGroup()
            case "path":
                b.addPath(addPathNodes(l[14]), pathFillType: l[13] == "0" ? .nonZero : .evenOdd, name: l[1], fill: brush(l[2]), fillAlpha: f(l, 3), stroke: brush(l[4]), strokeAlpha: f(l, 5),
                          strokeLineWidth: f(l, 6), strokeLineCap: l[7] == "1" ? .round : l[7] == "2" ? .square : .butt, strokeLineJoin: l[8] == "1" ? .round : l[8] == "2" ? .bevel : .miter,
                          strokeLineMiter: f(l, 9), trimPathStart: f(l, 10), trimPathEnd: f(l, 11), trimPathOffset: f(l, 12))
            default: break
            }
        }
        vector = b.build()
        targets = parseTargets(lines)
    }
}
#endif
