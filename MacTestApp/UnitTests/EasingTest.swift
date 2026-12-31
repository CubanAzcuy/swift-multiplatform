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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's EasingTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

// Android and Linux: there is no `Canvas(ImageBitmap)` on Apple's systems.
#if os(Android) || os(Linux)
private let BitmapSize = 128
private let Margin = 16

/// The androidDeviceTest one (the androidHostTest's is EasingTestAndroid). Each curve is drawn twice into a picture, as a path
/// and as lines from point to point of the easing, and the two are compared.
final class EasingTest: XCTestCase {
    func testEasing() throws {
        let paint = Paint()
        paint.style = .stroke
        paint.color = Color(1, 0, 0)
        paint.isAntiAlias = false
        let size = BitmapSize + 2 * Margin
        let m = CGFloat(Margin), s = CGFloat(BitmapSize)

        for cubic: [Float] in [[0.40, 0.00, 0.20, 1.0],      // FastOutSlowInEasing
                               [0.00, 0.00, 0.20, 1.0],      // LinearOutSlowInEasing
                               [0.40, 0.00, 1.00, 1.0],      // FastOutLinearInEasing
                               [0.34, 1.56, 0.64, 1.0],      // EaseOutBack (overshoot)
                               [0.00, 1.00, 0.00, 1.0]] {
            let path = Path()
            path.moveTo(m, m)
            path.cubicTo(m + CGFloat(cubic[0]) * s, m + CGFloat(cubic[1]) * s, m + CGFloat(cubic[2]) * s, m + CGFloat(cubic[3]) * s,
                         m + s, m + s)
            let reference = try XCTUnwrap(ImageBitmap(width: size, height: size, config: .argb8888))
            reference.density = 1        // a pixel is a pixel, as Compose draws on a bitmap
            Canvas(reference).drawPath(path, paint)

            let easing = CubicBezierEasing(cubic[0], cubic[1], cubic[2], cubic[3])
            let subject = try XCTUnwrap(ImageBitmap(width: size, height: size, config: .argb8888))
            subject.density = 1
            let canvas = Canvas(subject)
            var x0: Float = 0, y0: Float = 0
            for x in 1..<BitmapSize {
                let x1 = Float(x) / Float(BitmapSize)
                let y1 = easing.transform(x1)
                canvas.drawLine(CGPoint(x: m + CGFloat(x0) * s, y: m + CGFloat(y0) * s),
                                CGPoint(x: m + CGFloat(x1) * s, y: m + CGFloat(y1) * s), paint)
                x0 = x1
                y0 = y1
            }
            // Up to 32 pixels may differ in a 128x128 picture, for how the two are rasterized.
            compareBitmaps(reference, subject, 32)
        }
    }

    private func compareBitmaps(_ bitmap1: ImageBitmap, _ bitmap2: ImageBitmap, _ errorCount: Int, threshold: Int = 1) {
        XCTAssertEqual(bitmap1.width, bitmap2.width)
        XCTAssertEqual(bitmap1.height, bitmap2.height)
        var p1 = [UInt32](repeating: 0, count: bitmap1.width * bitmap1.height)
        var p2 = p1
        bitmap1.readPixels(&p1)
        bitmap2.readPixels(&p2)
        XCTAssertTrue(p1.contains { $0 != 0 }, "nothing was drawn")
        var count = 0
        for i in p1.indices {
            func part(_ p: UInt32, _ shift: Int) -> Int { Int((p >> shift) & 0xFF) }
            if [16, 8, 0].contains(where: { abs(part(p1[i], $0) - part(p2[i], $0)) > threshold }) { count += 1 }
        }
        XCTAssertLessThanOrEqual(count, errorCount, "different pixels with error threshold=\(threshold)")
    }
}
#endif
