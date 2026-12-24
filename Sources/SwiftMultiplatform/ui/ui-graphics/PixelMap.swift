/*
 * Copyright 2020 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: translated to Swift; readPixels has no offset or stride, so neither has toPixelMap.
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
    func toPixelMap(startX: Int = 0, startY: Int = 0, width: Int? = nil, height: Int? = nil) -> PixelMap {
        let w = width ?? self.width, h = height ?? self.height
        var buffer: [UInt32] = []
        readPixels(&buffer, startX: startX, startY: startY, width: w, height: h)
        return PixelMap(buffer: buffer, width: w, height: h, bufferOffset: 0, stride: w)
    }
}
#endif
