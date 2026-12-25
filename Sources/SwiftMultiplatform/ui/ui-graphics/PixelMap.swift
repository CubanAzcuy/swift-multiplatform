/*
 * Copyright 2020 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: translated to Swift.
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public struct PixelMap {
    public let buffer: [UInt32]
    public let width: Int
    public let height: Int
    public let bufferOffset: Int
    public let stride: Int

    public init(buffer: [UInt32], width: Int, height: Int, bufferOffset: Int, stride: Int) {
        self.buffer = buffer; self.width = width; self.height = height
        self.bufferOffset = bufferOffset; self.stride = stride
    }
    public subscript(x: Int, y: Int) -> Color {
        let c = buffer[bufferOffset + y * stride + x]
        return Color(Float((c >> 16) & 0xFF) / 255, Float((c >> 8) & 0xFF) / 255, Float(c & 0xFF) / 255, Float(c >> 24) / 255)
    }
}

public extension ImageBitmap {
    /// Compose's `readPixels` into a part of `buffer`: rows start `stride` apart from `bufferOffset` on. The buffer keeps
    /// its size.
    func readPixels(into buffer: inout [UInt32], startX: Int = 0, startY: Int = 0, width: Int? = nil, height: Int? = nil,
                    bufferOffset: Int, stride: Int? = nil) {
        let w = width ?? self.width, h = height ?? self.height, step = stride ?? w
        precondition(startX >= 0 && startY >= 0 && w >= 0 && h >= 0 && startX + w <= self.width && startY + h <= self.height, "Out of the picture")
        guard w > 0, h > 0 else { return }
        precondition(abs(step) >= w && bufferOffset >= 0 && min(bufferOffset, bufferOffset + (h - 1) * step) >= 0
                     && max(bufferOffset, bufferOffset + (h - 1) * step) + w <= buffer.count, "The buffer is too small")
        var read: [UInt32] = []
        readPixels(&read, startX: startX, startY: startY, width: w, height: h)
        guard read.count >= w * h else { return }
        for y in 0..<h { buffer.replaceSubrange(bufferOffset + y * step ..< bufferOffset + y * step + w, with: read[y * w ..< (y + 1) * w]) }
    }

    /// With a `buffer`, the pixels go into a copy of it from `bufferOffset` on, rows `stride` apart.
    func toPixelMap(startX: Int = 0, startY: Int = 0, width: Int? = nil, height: Int? = nil, buffer: [UInt32]? = nil,
                    bufferOffset: Int = 0, stride: Int? = nil) -> PixelMap {
        let w = width ?? self.width, h = height ?? self.height, step = stride ?? w
        if var given = buffer {
            readPixels(into: &given, startX: startX, startY: startY, width: w, height: h, bufferOffset: bufferOffset, stride: step)
            return PixelMap(buffer: given, width: w, height: h, bufferOffset: bufferOffset, stride: step)
        }
        var own: [UInt32] = []
        readPixels(&own, startX: startX, startY: startY, width: w, height: h)
        return PixelMap(buffer: own, width: w, height: h, bufferOffset: 0, stride: w)
    }
}
#endif
