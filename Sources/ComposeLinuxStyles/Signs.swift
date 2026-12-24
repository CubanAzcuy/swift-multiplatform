/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for MetalCompose: our own small drawings for the controls, so that no desktop's icons are copied.
#if os(Linux)
import ComposeFoundation
import MetalCompose

enum Turn { case left, right, up, down }

extension DrawScope {
    /// Points are on a square of 10; the drawing fills the canvas.
    private func stroke(_ color: Color, _ points: [(CGFloat, CGFloat)], _ width: CGFloat = 1.6) {
        let k = size.width / 10
        for n in points.indices.dropFirst() {
            drawLine(color, start: CGPoint(x: points[n - 1].0 * k, y: points[n - 1].1 * k), end: CGPoint(x: points[n].0 * k, y: points[n].1 * k), strokeWidth: width, cap: .round)
        }
    }
    func drawCheck(_ c: Color) { stroke(c, [(1.5, 5.5), (4, 8), (8.5, 2.5)], 2) }
    func drawCross(_ c: Color) { stroke(c, [(2.5, 2.5), (7.5, 7.5)]); stroke(c, [(7.5, 2.5), (2.5, 7.5)]) }
    func drawMinus(_ c: Color) { stroke(c, [(2, 5), (8, 5)]) }
    func drawPlus(_ c: Color) { stroke(c, [(2, 5), (8, 5)]); stroke(c, [(5, 2), (5, 8)]) }
    func drawChevron(_ c: Color, _ turn: Turn) {
        switch turn {
        case .left: stroke(c, [(6.5, 2), (3.5, 5), (6.5, 8)])
        case .right: stroke(c, [(3.5, 2), (6.5, 5), (3.5, 8)])
        case .up: stroke(c, [(2, 6.5), (5, 3.5), (8, 6.5)])
        case .down: stroke(c, [(2, 3.5), (5, 6.5), (8, 3.5)])
        }
    }
    func drawTriangle(_ c: Color) {
        let k = size.width / 10, p = Path()
        p.moveTo(2 * k, 3.5 * k); p.lineTo(8 * k, 3.5 * k); p.lineTo(5 * k, 7 * k); p.close()
        drawPath(p, color: c)
    }
    func drawSearch(_ c: Color) {
        let k = size.width / 10
        drawCircle(c, radius: 3 * k, center: CGPoint(x: 4.2 * k, y: 4.2 * k), style: .stroke(width: 1.6))
        stroke(c, [(6.5, 6.5), (9, 9)])
    }
    func drawCalendar(_ c: Color) {
        let k = size.width / 10
        drawRoundRect(c, topLeft: CGPoint(x: k, y: 2 * k), size: CGSize(width: 8 * k, height: 7 * k), cornerRadius: 1.5 * k, style: .stroke(width: 1.4))
        stroke(c, [(1, 4.3), (9, 4.3)], 1.4); stroke(c, [(3, 1), (3, 2.5)], 1.4); stroke(c, [(7, 1), (7, 2.5)], 1.4)
    }
    func drawClock(_ c: Color) {
        let k = size.width / 10
        drawCircle(c, radius: 4 * k, center: CGPoint(x: 5 * k, y: 5 * k), style: .stroke(width: 1.4))
        stroke(c, [(5, 2.8), (5, 5), (7, 6)], 1.4)
    }
}
#endif
