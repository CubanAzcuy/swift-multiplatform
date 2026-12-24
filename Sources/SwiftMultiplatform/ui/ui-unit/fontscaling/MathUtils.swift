/*
 * Copyright 2022 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: translated to Swift.
 */

enum MathUtils {
    static func lerp(_ start: Float, _ stop: Float, _ amount: Float) -> Float { start + (stop - start) * amount }
    static func lerpInv(_ a: Float, _ b: Float, _ value: Float) -> Float { a != b ? (value - a) / (b - a) : 0 }
    static func constrainedMap(_ rangeMin: Float, _ rangeMax: Float, _ valueMin: Float, _ valueMax: Float, _ value: Float) -> Float {
        lerp(rangeMin, rangeMax, max(0, min(1, lerpInv(valueMin, valueMax, value))))
    }
}
