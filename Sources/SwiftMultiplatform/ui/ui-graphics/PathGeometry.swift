/*
 * Copyright 2024 The Android Open Source Project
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

public extension Path {
    enum Direction: Hashable {
        case clockwise, counterClockwise
        public static let Clockwise = Direction.clockwise, CounterClockwise = Direction.counterClockwise
    }

    /// One contour that only ever turns one way, and once round (Skia's `isConvex`). Worked out on each call.
    var isConvex: Bool {
        let contours = flatten(cgPath).filter { c in c.points.contains(where: { $0 != c.points.first }) }
        if contours.count != 1 { return contours.isEmpty }
        var points = [CGPoint]()
        for p in contours[0].points where points.isEmpty || abs(p.x - points[points.count - 1].x) + abs(p.y - points[points.count - 1].y) > 1e-4 { points.append(p) }
        if points.count > 1, abs(points[0].x - points[points.count - 1].x) + abs(points[0].y - points[points.count - 1].y) <= 1e-4 { points.removeLast() }
        let n = points.count
        guard n > 2 else { return true }
        var sign: CGFloat = 0, turned: CGFloat = 0
        for i in 0..<n {
            let a = points[i], b = points[(i + 1) % n], c = points[(i + 2) % n]
            let x = b.x - a.x, y = b.y - a.y, u = c.x - b.x, v = c.y - b.y
            let cross = x * v - y * u, dot = x * u + y * v
            turned += abs(atan2(cross, dot))
            guard abs(cross) > 1e-6 * hypot(x, y) * hypot(u, v) else { continue }
            if sign == 0 { sign = cross } else if (cross > 0) != (sign > 0) { return false }
        }
        return turned < 2 * .pi + 0.1
    }

    /// Which way the first contour goes round.
    func computeDirection() -> Direction {
        var first = true, area: Float = 0, startX: Float = 0, startY: Float = 0, endX: Float = 0, endY: Float = 0
        for segment in iterator() {
            let p = segment.points
            switch segment.type {
            case .move:
                if !first { return area >= 0 ? .clockwise : .counterClockwise }
                first = false
                startX = p[0]; startY = p[1]
            case .line:
                area += cubicArea(p[0], p[1], p[0], p[1], p[2], p[3], p[2], p[3])
                endX = p[2]; endY = p[3]
            case .quadratic:
                let c1x = p[0] + 2 / 3 * (p[2] - p[0]), c1y = p[1] + 2 / 3 * (p[3] - p[1])
                let c2x = p[4] + 2 / 3 * (p[2] - p[4]), c2y = p[5] + 2 / 3 * (p[3] - p[5])
                area += cubicArea(p[0], p[1], c1x, c1y, c2x, c2y, p[4], p[5])
                endX = p[4]; endY = p[5]
            case .cubic:
                area += cubicArea(p[0], p[1], p[2], p[3], p[4], p[5], p[6], p[7])
                endX = p[6]; endY = p[7]
            case .close:
                if abs(endX - startX) > 0.001 || abs(endY - startY) > 0.001 {
                    area += cubicArea(endX, endY, endX, endY, startX, startY, startX, startY)
                    endX = startX; endY = startY
                }
            case .conic, .done: break
            }
        }
        return area >= 0 ? .clockwise : .counterClockwise
    }

    /// One path for each contour that draws something.
    @discardableResult
    func divide(_ contours: [Path] = []) -> [Path] {
        var contours = contours, path = Path(), first = true, isEmpty = true
        for segment in iterator() {
            let p = segment.points.map { CGFloat($0) }
            switch segment.type {
            case .move:
                if !first && !isEmpty { contours.append(path); path = Path() }
                first = false
                isEmpty = true
                path.moveTo(p[0], p[1])
            case .line: path.lineTo(p[2], p[3]); isEmpty = false
            case .quadratic: path.quadraticTo(p[2], p[3], p[4], p[5]); isEmpty = false
            case .cubic: path.cubicTo(p[2], p[3], p[4], p[5], p[6], p[7]); isEmpty = false
            case .close: path.close()
            case .conic, .done: break
            }
        }
        if !first && !isEmpty { contours.append(path) }
        return contours
    }

    /// The same outline drawn backwards, added to `destination`.
    @discardableResult
    func reverse(_ destination: Path = Path()) -> Path {
        let segments = Array(iterator())
        let data = segments.filter { $0.type != .close }.map { $0.points.map { CGFloat($0) } }
        var insertMove = true, insertClose = false
        var dataIndex = data.count, points: [CGFloat] = []
        for segment in segments.reversed() {
            if insertMove {
                dataIndex -= 1
                points = data[dataIndex]
                destination.moveTo(points[points.count - 2], points[points.count - 1])
                insertMove = false
            } else {
                points = data[dataIndex]
            }
            switch segment.type {
            case .move:
                if insertClose { destination.close(); insertClose = false }
                insertMove = true
            case .line: destination.lineTo(points[0], points[1]); dataIndex -= 1
            case .quadratic: destination.quadraticTo(points[2], points[3], points[0], points[1]); dataIndex -= 1
            case .cubic: destination.cubicTo(points[4], points[5], points[2], points[3], points[0], points[1]); dataIndex -= 1
            case .close: insertClose = true
            case .conic, .done: break
            }
        }
        if insertClose { destination.close() }
        return destination
    }
}

private func cubicArea(_ x0: Float, _ y0: Float, _ x1: Float, _ y1: Float, _ x2: Float, _ y2: Float, _ x3: Float, _ y3: Float) -> Float {
    var area = (y3 - y0) * (x1 + x2) - (x3 - x0) * (y1 + y2) + y1 * (x0 - x2)
    area = area - x1 * (y0 - y2) + y3 * (x2 + x0 / 3) - x3 * (y2 + y0 / 3)
    return area * 3 / 20
}
#endif
