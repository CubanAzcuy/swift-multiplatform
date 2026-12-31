/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: our own small drawings for the controls, so that no desktop's icons are copied.
#if os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformMaterial3

enum Turn { case left, right, up, down }

/// A small one colour drawing for a row, a tab or a toolbar button. Ours, not a desktop's icons; an app can make its own.
public struct LinuxSign: Equatable {
    public let name: String, draw: (DrawScope, Color) -> Void
    public init(_ name: String, _ draw: @escaping (DrawScope, Color) -> Void) { self.name = name; self.draw = draw }
    public static func == (a: LinuxSign, b: LinuxSign) -> Bool { a.name == b.name }

    public static let gear = LinuxSign("gear") { $0.drawGear($1) }
    public static let appearance = LinuxSign("appearance") { $0.drawHalf($1) }
    public static let bell = LinuxSign("bell") { $0.drawBell($1) }
    public static let sound = LinuxSign("sound") { $0.drawSpeaker($1) }
    public static let keyboard = LinuxSign("keyboard") { $0.drawKeys($1) }
    public static let info = LinuxSign("info") { $0.drawInfo($1) }
    public static let search = LinuxSign("search") { $0.drawSearch($1) }
    public static let sidebar = LinuxSign("sidebar") { $0.drawSidebar($1) }
    public static let clear = LinuxSign("clear") { $0.drawCross($1) }
    public static let selectAll = LinuxSign("select all") { $0.drawCheck($1) }
    public static let refresh = LinuxSign("refresh") { $0.drawRefresh($1) }
    public static let download = LinuxSign("download") { $0.drawDownload($1) }
}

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
    private func ringed(_ c: Color, _ radius: CGFloat, _ x: CGFloat = 5, _ y: CGFloat = 5) {
        let k = size.width / 10
        drawCircle(c, radius: radius * k, center: CGPoint(x: x * k, y: y * k), style: .stroke(width: 1.4))
    }
    func drawGear(_ c: Color) {
        ringed(c, 2.6); ringed(c, 0.9)
        for (a, b) in [((5.0, 0.8), (5.0, 2.2)), ((5, 7.8), (5, 9.2)), ((0.8, 5), (2.2, 5)), ((7.8, 5), (9.2, 5)), ((2, 2), (3, 3)), ((7, 7), (8, 8)), ((8, 2), (7, 3)), ((3, 7), (2, 8))] {
            stroke(c, [(CGFloat(a.0), CGFloat(a.1)), (CGFloat(b.0), CGFloat(b.1))], 1.6)
        }
    }
    func drawHalf(_ c: Color) { ringed(c, 4); for x in [5.6, 6.8, 8.0] { stroke(c, [(CGFloat(x), x > 7 ? 3.5 : 2), (CGFloat(x), x > 7 ? 6.5 : 8)], 1.2) } }
    func drawBell(_ c: Color) { stroke(c, [(2, 7.5), (3, 6.5), (3, 4), (4, 2.2), (6, 2.2), (7, 4), (7, 6.5), (8, 7.5), (2, 7.5)], 1.3); stroke(c, [(4.3, 9), (5.7, 9)], 1.3) }
    func drawSpeaker(_ c: Color) { stroke(c, [(1.5, 3.8), (3, 3.8), (5.5, 1.8), (5.5, 8.2), (3, 6.2), (1.5, 6.2), (1.5, 3.8)], 1.3); stroke(c, [(7.2, 3.5), (8, 5), (7.2, 6.5)], 1.3) }
    func drawKeys(_ c: Color) {
        stroke(c, [(1, 2.5), (9, 2.5), (9, 7.5), (1, 7.5), (1, 2.5)], 1.3); stroke(c, [(3, 6), (7, 6)], 1.2)
        for x in [2.8, 5, 7.2] { stroke(c, [(CGFloat(x), 4.2), (CGFloat(x) + 0.1, 4.2)], 1.4) }
    }
    func drawInfo(_ c: Color) { ringed(c, 4); stroke(c, [(5, 4.6), (5, 7.2)], 1.5); stroke(c, [(5, 2.8), (5.05, 2.8)], 1.7) }
    func drawSidebar(_ c: Color) { stroke(c, [(1, 2), (9, 2), (9, 8), (1, 8), (1, 2)], 1.3); stroke(c, [(3.8, 2), (3.8, 8)], 1.3) }
    func drawRefresh(_ c: Color) { stroke(c, [(8, 3.5), (6.5, 2), (3.5, 2), (2, 3.5), (2, 6.5), (3.5, 8), (6.5, 8), (8, 6.5)], 1.3); stroke(c, [(8.2, 1.2), (8.2, 3.8), (5.6, 3.8)], 1.3) }
    func drawDownload(_ c: Color) { stroke(c, [(5, 1), (5, 6.5)], 1.4); stroke(c, [(2.8, 4.5), (5, 6.8), (7.2, 4.5)], 1.4); stroke(c, [(2, 9), (8, 9)], 1.4) }
    func drawClock(_ c: Color) {
        let k = size.width / 10
        drawCircle(c, radius: 4 * k, center: CGPoint(x: 5 * k, y: 5 * k), style: .stroke(width: 1.4))
        stroke(c, [(5, 2.8), (5, 5), (7, 6)], 1.4)
    }
}
#endif
