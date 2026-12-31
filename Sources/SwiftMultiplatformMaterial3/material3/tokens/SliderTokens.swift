/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: converted to Swift by script, values unchanged.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform

enum SliderTokens {
    static var activeContainerOpacity: Float { 1 }
    static var activeHandleHeight: CGFloat { 44 }
    static var activeHandleLeadingSpace: CGFloat { 6 }
    static var activeHandlePadding: CGFloat { 6 }
    static func activeHandleShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var activeHandleTrailingSpace: CGFloat { 6 }
    static var activeHandleWidth: CGFloat { 4 }
    static func activeTrackColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static var activeTrackHeight: CGFloat { 16 }
    static func activeTrackShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static func activeTrackShapeLeading(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static func disabledActiveTrackColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledActiveTrackOpacity: Float { 0.38 }
    static func disabledHandleColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledHandleOpacity: Float { 0.38 }
    static var disabledHandleWidth: CGFloat { 4 }
    static func disabledInactiveTrackColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static var disabledInactiveTrackOpacity: Float { 0.12 }
    static func disabledStopColor(_ c: MaterialColorScheme) -> Color { c.onSurface }
    static func focusActiveTrackColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static var focusHandleWidth: CGFloat { 2 }
    static func focusInactiveTrackColor(_ c: MaterialColorScheme) -> Color { c.secondaryContainer }
    static func focusStopColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func handleColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static var handleHeight: CGFloat { 44 }
    static func handleShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var handleWidth: CGFloat { 4 }
    static func hoverHandleColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static var hoverHandleWidth: CGFloat { 4 }
    static func hoverStopColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static var inactiveContainerOpacity: Float { 1 }
    static func inactiveTrackColor(_ c: MaterialColorScheme) -> Color { c.secondaryContainer }
    static var inactiveTrackHeight: CGFloat { 16 }
    static func inactiveTrackShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static func labelContainerColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func labelTextColor(_ c: MaterialColorScheme) -> Color { c.inverseOnSurface }
    static func pressedActiveTrackColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func pressedHandleColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static var pressedHandleWidth: CGFloat { 2 }
    static func pressedInactiveTrackColor(_ c: MaterialColorScheme) -> Color { c.secondaryContainer }
    static func pressedStopColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func sliderActiveHandleColor(_ c: MaterialColorScheme) -> Color { c.primary }
    static func stopIndicatorColor(_ c: MaterialColorScheme) -> Color { c.secondaryContainer }
    static func stopIndicatorColorSelected(_ c: MaterialColorScheme) -> Color { c.secondaryContainer }
    static func stopIndicatorShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var stopIndicatorSize: CGFloat { 4 }
    static var stopIndicatorTrailingSpace: CGFloat { 6 }
    static var valueIndicatorActiveBottomSpace: CGFloat { 12 }
    static func valueIndicatorContainerColor(_ c: MaterialColorScheme) -> Color { c.inverseSurface }
    static func valueIndicatorLabelTextColor(_ c: MaterialColorScheme) -> Color { c.inverseOnSurface }
    static func valueIndicatorLabelTextFont(_ t: MaterialTypography) -> TextStyle { t.labelLarge }
}
#endif
