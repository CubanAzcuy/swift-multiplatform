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
    /// Adds the path described by SVG path data.
    func addSvg(_ pathData: String) { PathParser().parsePathString(pathData).toPath(self) }

    func toSvg(asDocument: Bool = false) -> String {
        var out = ""
        let bounds = getBounds()
        if asDocument {
            out += "<svg xmlns=\"http://www.w3.org/2000/svg\" "
            out += "viewBox=\"\(Float(bounds.minX)) \(Float(bounds.minY)) \(Float(bounds.width)) \(Float(bounds.height))\">\n"
        }
        var iterator = iterator()
        var lastType = PathSegment.Kind.done
        if iterator.hasNext() {
            if asDocument { out += fillType == .evenOdd ? "  <path fill-rule=\"evenodd\" d=\"" : "  <path d=\"" }
            while let segment = iterator.next() {
                let p = segment.points
                let command: String
                switch segment.type {
                case .move: command = "M"
                case .line: command = "L"
                case .quadratic: command = "Q"
                case .cubic: command = "C"
                case .close: command = "Z"
                case .conic, .done: continue
                }
                out += segment.type != lastType ? command : " "
                // The first point is where the piece starts, which SVG has already.
                out += p.dropFirst(segment.type == .move ? 0 : 2).map { "\($0)" }.joined(separator: " ")
                lastType = segment.type
            }
            if asDocument { out += "\"/>\n" }
        }
        if asDocument { out += "</svg>\n" }
        return out
    }
}
#endif
