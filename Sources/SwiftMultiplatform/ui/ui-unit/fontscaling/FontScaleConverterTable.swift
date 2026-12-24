/*
 * Copyright 2022 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: translated to Swift.
 */

/// Font sizes between the entries are interpolated; past the last one its ratio is kept.
public final class FontScaleConverterTable: FontScaleConverter, Equatable {
    private let fromSp: [Float], toDp: [Float]
    public init(_ fromSp: [Float], _ toDp: [Float]) {
        precondition(fromSp.count == toDp.count && !fromSp.isEmpty, "Array lengths must match and be nonzero")
        self.fromSp = fromSp; self.toDp = toDp
    }
    public func convertDpToSp(_ dp: Float) -> Float { Self.lookupAndInterpolate(dp, toDp, fromSp) }
    public func convertSpToDp(_ sp: Float) -> Float { Self.lookupAndInterpolate(sp, fromSp, toDp) }
    public static func == (a: FontScaleConverterTable, b: FontScaleConverterTable) -> Bool { a.fromSp == b.fromSp && a.toDp == b.toDp }

    private static func lookupAndInterpolate(_ sourceValue: Float, _ sourceValues: [Float], _ targetValues: [Float]) -> Float {
        let positive = abs(sourceValue)
        let sign: Float = sourceValue > 0 ? 1 : sourceValue < 0 ? -1 : 0
        var lowerIndex = -1
        while lowerIndex + 1 < sourceValues.count && sourceValues[lowerIndex + 1] <= positive { lowerIndex += 1 }
        if lowerIndex >= 0 && sourceValues[lowerIndex] == positive { return sign * targetValues[lowerIndex] }
        var startSp: Float = 0, startDp: Float = 0
        if lowerIndex >= sourceValues.count - 1 {
            startSp = sourceValues[sourceValues.count - 1]
            startDp = targetValues[sourceValues.count - 1]
            if startSp == 0 { return 0 }
            return sourceValue * (startDp / startSp)
        }
        if lowerIndex >= 0 { startSp = sourceValues[lowerIndex]; startDp = targetValues[lowerIndex] }
        return sign * MathUtils.constrainedMap(startDp, targetValues[lowerIndex + 1], startSp, sourceValues[lowerIndex + 1], positive)
    }
}
