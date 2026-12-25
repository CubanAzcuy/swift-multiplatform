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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A shape on its way from `start` to `end`. Remember it: it compares by identity.
public func MorphPolygonShape(start: PolygonShape, end: PolygonShape, progress: @escaping () -> Float) -> Shape {
    let morphing = MorphPolygonShapeImpl(start, end, progress)
    return GenericShape { path, size, layoutDirection in path.cgPath.addPath(morphing.createPath(size, layoutDirection)) }
}

private final class MorphPolygonShapeImpl {
    private let start, end: PolygonShape
    private let progress: () -> Float
    private var morph: Morph?
    private var startPolygon, endPolygon: RoundedPolygon?
    private var startPath, endPath: CGPath?
    private var lastProgress = Float.nan
    private var lastPath: CGPath?
    private let path = Path()

    init(_ start: PolygonShape, _ end: PolygonShape, _ progress: @escaping () -> Float) {
        self.start = start; self.end = end; self.progress = progress
    }

    func createPath(_ size: CGSize, _ layoutDirection: LayoutDirection) -> CGPath {
        guard size.width > 0, size.height > 0 else { return CGMutablePath() }
        let startPoly = start.resolvePolygon(size, layoutDirection), endPoly = end.resolvePolygon(size, layoutDirection)
        if startPoly !== startPolygon || endPoly !== endPolygon {
            morph = Morph(startPoly, endPoly)
            startPolygon = startPoly
            endPolygon = endPoly
            startPath = nil
            endPath = nil
            lastProgress = .nan
            lastPath = nil
        }
        let p = progress()
        if p <= 0 {
            if startPath == nil { startPath = startPoly.asComposePath().cgPath }
            return startPath!
        }
        if p >= 1 {
            if endPath == nil { endPath = endPoly.asComposePath().cgPath }
            return endPath!
        }
        if p == lastProgress, let lastPath { return lastPath }
        let outline = morph!.toPath(progress: p, path: path).snapshot()
        lastProgress = p
        lastPath = outline
        return outline
    }
}
#endif
