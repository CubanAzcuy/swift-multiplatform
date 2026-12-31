/*
 * Copyright 2024 The Android Open Source Project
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
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// A wavy bar that fills up to `progress` (0 to 1), read while drawing. `amplitude` gives the wave's height (0 to 1) for a progress, `waveSpeed` how far it moves in a second.
public func LinearWavyProgressIndicator(progress: @escaping () -> Float, modifier: Modifier = .empty, color: Color? = nil, trackColor: Color? = nil,
                                        stroke: StrokeStyle = WavyProgressIndicatorDefaults.linearIndicatorStroke, trackStroke: StrokeStyle = WavyProgressIndicatorDefaults.linearTrackStroke,
                                        gapSize: CGFloat = WavyProgressIndicatorDefaults.LinearIndicatorTrackGapSize, stopSize: CGFloat = WavyProgressIndicatorDefaults.LinearTrackStopIndicatorSize,
                                        amplitude: @escaping (Float) -> Float = WavyProgressIndicatorDefaults.indicatorAmplitude,
                                        wavelength: CGFloat = WavyProgressIndicatorDefaults.LinearDeterminateWavelength, waveSpeed: CGFloat? = nil,
                                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameFunction(progress), modifier, color as Any, trackColor as Any, stroke, trackStroke, gapSize, stopSize, SameFunction(amplitude), wavelength, waveSpeed as Any]) {
        typealias D = WavyProgressIndicatorDefaults
        let coerced = { let p = progress(); return p.isNaN ? 0 : min(max(p, 0), 1) }
        Spacer(modifier.increaseVerticalSemanticsBounds().progressValue(coerced).size(D.LinearContainerWidth, D.LinearContainerHeight).clipToBounds()
            .linearWavyProgressIndicator(.init(color: color ?? D.indicatorColor, trackColor: trackColor ?? D.trackColor, stroke: stroke, trackStroke: trackStroke, gapSize: gapSize, wavelength: wavelength,
                                               waveSpeed: waveSpeed ?? wavelength), fractions: { [0, coerced()] }, amplitude: { amplitude(coerced()) }, stopSize: stopSize), file: file, line: line, column: column)
    }
}

/// A wavy bar two lines run through while something of unknown length goes on.
public func LinearWavyProgressIndicator(modifier: Modifier = .empty, color: Color? = nil, trackColor: Color? = nil,
                                        stroke: StrokeStyle = WavyProgressIndicatorDefaults.linearIndicatorStroke, trackStroke: StrokeStyle = WavyProgressIndicatorDefaults.linearTrackStroke,
                                        gapSize: CGFloat = WavyProgressIndicatorDefaults.LinearIndicatorTrackGapSize, amplitude: Float = 1,
                                        wavelength: CGFloat = WavyProgressIndicatorDefaults.LinearIndeterminateWavelength, waveSpeed: CGFloat? = nil,
                                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [modifier, color as Any, trackColor as Any, stroke, trackStroke, gapSize, amplitude, wavelength, waveSpeed as Any]) {
        typealias D = WavyProgressIndicatorDefaults
        let l = LinearIndeterminateLines(rememberInfiniteTransition())
        Spacer(modifier.increaseVerticalSemanticsBounds().progressSemantics().size(D.LinearContainerWidth, D.LinearContainerHeight).clipToBounds()
            .linearWavyProgressIndicator(.init(color: color ?? D.indicatorColor, trackColor: trackColor ?? D.trackColor, stroke: stroke, trackStroke: trackStroke, gapSize: gapSize, wavelength: wavelength,
                                               waveSpeed: waveSpeed ?? wavelength), fractions: { [l.firstTail.value, l.firstHead.value, l.secondTail.value, l.secondHead.value] }, amplitude: { amplitude }, stopSize: nil),
               file: file, line: line, column: column)
    }
}

/// A wavy circle that fills up to `progress` (0 to 1).
public func CircularWavyProgressIndicator(progress: @escaping () -> Float, modifier: Modifier = .empty, color: Color? = nil, trackColor: Color? = nil,
                                          stroke: StrokeStyle = WavyProgressIndicatorDefaults.circularIndicatorStroke, trackStroke: StrokeStyle = WavyProgressIndicatorDefaults.circularTrackStroke,
                                          gapSize: CGFloat = WavyProgressIndicatorDefaults.CircularIndicatorTrackGapSize, amplitude: @escaping (Float) -> Float = WavyProgressIndicatorDefaults.indicatorAmplitude,
                                          wavelength: CGFloat = WavyProgressIndicatorDefaults.CircularWavelength, waveSpeed: CGFloat? = nil,
                                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameFunction(progress), modifier, color as Any, trackColor as Any, stroke, trackStroke, gapSize, SameFunction(amplitude), wavelength, waveSpeed as Any]) {
        typealias D = WavyProgressIndicatorDefaults
        let coerced = { let p = progress(); return p.isNaN ? 0 : min(max(p, 0), 1) }
        Spacer(modifier.size(D.CircularContainerSize).circularWavyProgressIndicator(.init(color: color ?? D.indicatorColor, trackColor: trackColor ?? D.trackColor, stroke: stroke, trackStroke: trackStroke,
                                                                                          gapSize: gapSize, wavelength: wavelength, waveSpeed: waveSpeed ?? wavelength), progress: coerced, amplitude: { amplitude(coerced()) })
            .progressValue(coerced), file: file, line: line, column: column)
    }
}

/// A wavy circle that turns while something of unknown length goes on.
public func CircularWavyProgressIndicator(modifier: Modifier = .empty, color: Color? = nil, trackColor: Color? = nil,
                                          stroke: StrokeStyle = WavyProgressIndicatorDefaults.circularIndicatorStroke, trackStroke: StrokeStyle = WavyProgressIndicatorDefaults.circularTrackStroke,
                                          gapSize: CGFloat = WavyProgressIndicatorDefaults.CircularIndicatorTrackGapSize, amplitude: Float = 1,
                                          wavelength: CGFloat = WavyProgressIndicatorDefaults.CircularWavelength, waveSpeed: CGFloat? = nil,
                                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [modifier, color as Any, trackColor as Any, stroke, trackStroke, gapSize, amplitude, wavelength, waveSpeed as Any]) {
        typealias D = WavyProgressIndicatorDefaults
        Spacer(modifier.size(D.CircularContainerSize).progressSemantics().circularWavyProgressIndicator(.init(color: color ?? D.indicatorColor, trackColor: trackColor ?? D.trackColor, stroke: stroke, trackStroke: trackStroke,
                                                                                          gapSize: gapSize, wavelength: wavelength, waveSpeed: waveSpeed ?? wavelength), progress: nil, amplitude: { amplitude }),
               file: file, line: line, column: column)
    }
}

public enum WavyProgressIndicatorDefaults {
    public static let ProgressAnimationSpec = AnimationSpec.tween(durationMillis: 500, easing: LinearEasing)
    public static var indicatorColor: Color { ProgressIndicatorTokens.activeIndicatorColor(LocalMaterialColorScheme.current) }
    public static var trackColor: Color { ProgressIndicatorTokens.trackColor(LocalMaterialColorScheme.current) }
    public static let linearIndicatorStroke = StrokeStyle(width: LinearProgressIndicatorTokens.activeThickness, cap: .round)
    public static let circularIndicatorStroke = StrokeStyle(width: CircularProgressIndicatorTokens.activeThickness, cap: .round)
    public static let linearTrackStroke = StrokeStyle(width: LinearProgressIndicatorTokens.trackThickness, cap: .round)
    public static let circularTrackStroke = StrokeStyle(width: CircularProgressIndicatorTokens.trackThickness, cap: .round)
    public static let LinearDeterminateWavelength = LinearProgressIndicatorTokens.activeWaveWavelength
    public static let LinearIndeterminateWavelength = LinearProgressIndicatorTokens.indeterminateActiveWaveWavelength
    public static let LinearContainerHeight = LinearProgressIndicatorTokens.waveHeight
    public static let LinearContainerWidth: CGFloat = 240
    public static let LinearTrackStopIndicatorSize = LinearProgressIndicatorTokens.stopSize
    public static let CircularContainerSize = CircularProgressIndicatorTokens.waveSize
    public static let CircularWavelength = CircularProgressIndicatorTokens.activeWaveWavelength
    public static let LinearIndicatorTrackGapSize = LinearProgressIndicatorTokens.trackActiveSpace
    public static let CircularIndicatorTrackGapSize = CircularProgressIndicatorTokens.trackActiveSpace
    /// No wave right at the start and the end.
    public static let indicatorAmplitude: @Sendable (Float) -> Float = { $0 <= 0.1 || $0 >= 0.95 ? 0 : 1 }
}

let IncreasingAmplitudeAnimationSpec = AnimationSpec.tween(durationMillis: 500, easing: Easing(0.2, 0, 0, 1))
let DecreasingAmplitudeAnimationSpec = AnimationSpec.tween(durationMillis: 500, easing: Easing(0.3, 0, 0.8, 0.15))
#endif
