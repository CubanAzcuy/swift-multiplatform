/*
 * Copyright 2022 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: translated to Swift; the tables are kept in a Dictionary behind a lock.
 */
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

/// Creates and keeps the converters for Android 14's non-linear font scaling.
public enum FontScaleConverterFactory {
    private static let scaleKeyMultiplier: Float = 100
    private static let commonFontSizes: [Float] = [8, 10, 12, 14, 18, 20, 24, 30, 100]
    private static let minScaleForNonLinear: Float = 1.03
    private static let lock = NSLock()
    nonisolated(unsafe) private static var lookupTables: [Int: any FontScaleConverter] = [
        115: FontScaleConverterTable(commonFontSizes, [9.2, 11.5, 13.8, 16.4, 19.8, 21.8, 25.2, 30, 100]),
        130: FontScaleConverterTable(commonFontSizes, [10.4, 13, 15.6, 18.8, 21.6, 23.6, 26.4, 30, 100]),
        150: FontScaleConverterTable(commonFontSizes, [12, 15, 18, 22, 24, 26, 28, 30, 100]),
        180: FontScaleConverterTable(commonFontSizes, [14.4, 18, 21.6, 24.4, 27.6, 30.8, 32.8, 34.8, 100]),
        200: FontScaleConverterTable(commonFontSizes, [16, 20, 24, 26, 30, 34, 36, 38, 100]),
    ]

    public static func isNonLinearFontScalingActive(_ fontScale: Float) -> Bool { fontScale >= minScaleForNonLinear }

    /// The converter for `fontScale`, or nil where sp are scaled linearly.
    public static func forScale(_ fontScale: Float) -> (any FontScaleConverter)? {
        if !isNonLinearFontScalingActive(fontScale) { return nil }
        lock.lock(); defer { lock.unlock() }
        let key = Int(fontScale * scaleKeyMultiplier)
        if let table = lookupTables[key] { return table }
        let keys = lookupTables.keys.sorted()
        guard let higher = keys.first(where: { $0 > key }) else {
            let converter = FontScaleConverterTable([1], [fontScale])
            lookupTables[key] = converter
            return converter
        }
        var startScale: Float = 1
        var startTable: any FontScaleConverter = FontScaleConverterTable(commonFontSizes, commonFontSizes)
        if let lower = keys.last(where: { $0 < key }) {
            startScale = Float(lower) / scaleKeyMultiplier
            startTable = lookupTables[lower]!
        }
        let point = MathUtils.constrainedMap(0, 1, startScale, Float(higher) / scaleKeyMultiplier, fontScale)
        let endTable = lookupTables[higher]!
        let dp = commonFontSizes.map { MathUtils.lerp(startTable.convertSpToDp($0), endTable.convertSpToDp($0), point) }
        let converter = FontScaleConverterTable(commonFontSizes, dp)
        lookupTables[key] = converter
        return converter
    }
}
