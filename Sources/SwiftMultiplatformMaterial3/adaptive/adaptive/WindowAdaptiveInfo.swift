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
// Modified for SwiftMultiplatform: translated to Swift. The window's size and folds come from LocalWindowInfo, whose containerSize is in dp.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

/// The window's size class and posture, with the large and extra-large width classes.
public func currentWindowAdaptiveInfoV2() -> WindowAdaptiveInfo { adaptiveInfo(supportLargeAndXLargeWidth: true) }

/// The window's size class and posture; readers recompose when the window changes.
@available(*, deprecated, message: "Please use currentWindowAdaptiveInfoV2 to support L and XL width size classes.")
public func currentWindowAdaptiveInfo(supportLargeAndXLargeWidth: Bool = false) -> WindowAdaptiveInfo {
    adaptiveInfo(supportLargeAndXLargeWidth: supportLargeAndXLargeWidth)
}

private func adaptiveInfo(supportLargeAndXLargeWidth: Bool) -> WindowAdaptiveInfo {
    let window = LocalWindowInfo.current
    let size = window.containerSize
    return WindowAdaptiveInfo(windowSizeClass: supportLargeAndXLargeWidth ? .computeFromDpSizeV2(size) : .computeFromDpSize(size),
                              windowPosture: calculatePosture(window.foldingFeatures))
}

/// The window's folds and hinges as a State.
public func collectFoldingFeaturesAsState(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> UpdatedRef<[FoldingFeature]> {
    rememberUpdatedState(LocalWindowInfo.current.foldingFeatures, file: file, line: line, column: column)
}

public func currentWindowDpSize() -> DpSize { LocalWindowInfo.current.containerSize }

/// In pixels, as Compose counts them.
public func currentWindowSize() -> IntSize {
    let size = LocalWindowInfo.current.containerSize, density = LocalDensity.current.density
    return IntSize(Int((size.width * density).rounded()), Int((size.height * density).rounded()))
}

public struct WindowAdaptiveInfo: Equatable, CustomStringConvertible {
    public let windowSizeClass: WindowSizeClass
    public let windowPosture: Posture
    public init(windowSizeClass: WindowSizeClass, windowPosture: Posture) { self.windowSizeClass = windowSizeClass; self.windowPosture = windowPosture }
    public var description: String { "WindowAdaptiveInfo(windowSizeClass=\(windowSizeClass), windowPosture=\(windowPosture))" }
}
#endif
