/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: Compose's BlurFilter (a Gaussian of the coverage, its radius as android.graphics.BlurMaskFilter's) made on the processor for Metal.
#if canImport(UIKit)
import UIKit
import Metal
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

#if !(os(Android) || os(Linux))
/// The coverage of a shadow, blurred, as an R8 texture that covers `rect` (in the shape's points).
struct ShadowMask {
    let texture: MTLTexture
    let rect: CGRect

    /// Drop: `path` filled, and for a path of its own shape stroked by the spread, then blurred. Inner: inside `path`, what the
    /// blurred hole (the shape moved by `offset` and shrunk by `spread`) leaves.
    init?(_ path: CGPath, inner: Bool, corner: CGFloat?, rect shapeRect: CGRect, radius: CGFloat, spread: CGFloat, offset: CGPoint,
          scale: CGFloat, device: MTLDevice) {
        // BlurMaskFilter's deviation for a radius, in pixels.
        let sigma = radius > 0 ? Float(radius * scale) * 0.57735 + 0.5 : 0
        let out = CGFloat((sigma * 3).rounded(.up)) / scale + (inner || corner != nil ? 0 : max(0, spread))
        let bounds = inner ? path.boundingBoxOfPath : path.boundingBoxOfPath.insetBy(dx: -out, dy: -out)
        guard bounds.width.isFinite, bounds.height.isFinite, bounds.width > 0, bounds.height > 0 else { return nil }
        let x0 = floor(bounds.minX * scale) - 1, y0 = floor(bounds.minY * scale) - 1
        let w = Int(ceil(bounds.maxX * scale) + 1 - x0), h = Int(ceil(bounds.maxY * scale) + 1 - y0)
        guard w > 0, h > 0, w <= 4096, h <= 4096 else { return nil }
        // The blur of an inner shadow looks past the shape.
        let pad = inner ? Int((sigma * 3).rounded(.up)) + 1 : 0
        let bw = w + 2 * pad, bh = h + 2 * pad

        func coverage(_ width: Int, _ height: Int, _ shift: Int, _ draw: (CGContext) -> Void) -> [UInt8]? {
            var data = [UInt8](repeating: 0, count: width * height)
            let ok = data.withUnsafeMutableBytes { raw -> Bool in
                guard let ctx = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
                ctx.translateBy(x: 0, y: CGFloat(height)); ctx.scaleBy(x: 1, y: -1)
                ctx.translateBy(x: CGFloat(shift) - x0, y: CGFloat(shift) - y0); ctx.scaleBy(x: scale, y: scale)
                ctx.setFillColor(gray: 1, alpha: 1); ctx.setStrokeColor(gray: 1, alpha: 1)
                draw(ctx)
                return true
            }
            return ok ? data : nil
        }

        var pixels: [UInt8]
        if !inner {
            guard var mask = coverage(w, h, 0, { ctx in
                ctx.addPath(path); ctx.fillPath()
                if corner == nil, spread > 0 { ctx.addPath(path); ctx.setLineWidth(spread * 2); ctx.strokePath() }
            }) else { return nil }
            ShadowMask.blur(&mask, w, h, sigma)
            pixels = mask
        } else {
            guard let shape = coverage(w, h, 0, { $0.addPath(path); $0.fillPath() }),
                  var hole = coverage(bw, bh, pad, { ctx in
                      ctx.translateBy(x: offset.x, y: offset.y)
                      if let corner {
                          let left = shapeRect.minX + spread, top = shapeRect.minY + spread
                          let r = CGRect(x: left, y: top, width: max(left, shapeRect.maxX - spread) - left, height: max(top, shapeRect.maxY - spread) - top)
                          if r.width > 0, r.height > 0 {
                              let c = min(corner, min(r.width, r.height) / 2)
                              ctx.addPath(CGPath(roundedRect: r, cornerWidth: c, cornerHeight: c, transform: nil)); ctx.fillPath()
                          }
                      } else {
                          ctx.addPath(path); ctx.fillPath()
                          if spread > 0 { ctx.setBlendMode(.copy); ctx.setStrokeColor(gray: 0, alpha: 1); ctx.addPath(path); ctx.setLineWidth(spread * 2); ctx.strokePath() }
                      }
                  }) else { return nil }
            ShadowMask.blur(&hole, bw, bh, sigma)
            pixels = shape
            for y in 0..<h {
                for x in 0..<w {
                    let i = y * w + x
                    pixels[i] = UInt8((Int(pixels[i]) * (255 - Int(hole[(y + pad) * bw + x + pad])) + 127) / 255)
                }
            }
        }

        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: w, height: h, mipmapped: false)
        d.usage = .shaderRead
        d.storageMode = .shared
        guard let tex = device.makeTexture(descriptor: d) else { return nil }
        tex.label = "ShadowMask"
        pixels.withUnsafeBytes { tex.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: $0.baseAddress!, bytesPerRow: w) }
        texture = tex
        rect = CGRect(x: x0 / scale, y: y0 / scale, width: CGFloat(w) / scale, height: CGFloat(h) / scale)
    }

    /// A Gaussian as three box blurs each way; nothing lies past the edges.
    private static func blur(_ data: inout [UInt8], _ w: Int, _ h: Int, _ sigma: Float) {
        guard sigma > 0 else { return }
        let ideal = (12 * sigma * sigma / 3 + 1).squareRoot()
        var low = Int(ideal); if low % 2 == 0 { low -= 1 }
        low = max(1, low)
        // How many of the three passes take the smaller box so the variance comes out right.
        let n = Float(low)
        let small = Int(((12 * sigma * sigma - 3 * n * n - 12 * n - 9) / (-4 * n - 4)).rounded())
        var line = [UInt8](repeating: 0, count: max(w, h))
        data.withUnsafeMutableBufferPointer { p in
            for pass in 0..<3 {
                let r = ((pass < small ? low : low + 2) - 1) / 2
                if r <= 0 { continue }
                func run(_ start: Int, _ step: Int, _ count: Int) {
                    for i in 0..<count { line[i] = p[start + i * step] }
                    var sum = 0
                    for i in 0...min(r, count - 1) { sum += Int(line[i]) }
                    let size = 2 * r + 1
                    for i in 0..<count {
                        p[start + i * step] = UInt8((sum + size / 2) / size)
                        if i + r + 1 < count { sum += Int(line[i + r + 1]) }
                        if i - r >= 0 { sum -= Int(line[i - r]) }
                    }
                }
                for y in 0..<h { run(y * w, 1, w) }
                for x in 0..<w { run(x, w, h) }
            }
        }
    }
}
#endif
#endif
