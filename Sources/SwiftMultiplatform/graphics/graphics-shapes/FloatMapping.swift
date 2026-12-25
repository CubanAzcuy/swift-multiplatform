/*
 * Copyright 2023 The Android Open Source Project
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

private func progressInRange(_ p: Float, _ from: Float, _ to: Float) -> Bool { to >= from ? p >= from && p <= to : p >= from || p <= to }

/// Maps along straight pieces between the given points; both sides run from 0 to 1 and around.
private func linearMap(_ xs: [Float], _ ys: [Float], _ x: Float) -> Float {
    precondition(x >= 0 && x <= 1, "Invalid progress: \(x)")
    let n = xs.count, a = xs.indices.first { progressInRange(x, xs[$0], xs[($0 + 1) % n]) }!, b = (a + 1) % n
    let w = positiveModulo(xs[b] - xs[a], 1), h = positiveModulo(ys[b] - ys[a], 1)
    return positiveModulo(ys[a] + h * (w < 0.001 ? 0.5 : positiveModulo(x - xs[a], 1) / w), 1)
}

struct DoubleMapper {
    private let source, target: [Float]
    init(_ mappings: [(Float, Float)]) {
        source = mappings.map(\.0); target = mappings.map(\.1)
        for p in [source, target] {
            precondition(p.allSatisfy { $0 >= 0 && $0 <= 1 }, "FloatMapping - Progress outside of range: \(p)")
            precondition(p.indices.dropFirst().filter { p[$0] < p[$0 - 1] }.count <= 1, "FloatMapping - Progress wraps more than once: \(p)")
        }
    }
    func map(_ x: Float) -> Float { linearMap(source, target, x) }
    func mapBack(_ x: Float) -> Float { linearMap(target, source, x) }
}
#endif
