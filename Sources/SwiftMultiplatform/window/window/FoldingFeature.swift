/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: androidx.window.layout.FoldingFeature from window 1.5.1 as a value in Swift; bounds are in dp, from the window's top left.
#if canImport(UIKit) || os(Android) || os(Linux)
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif

/// A fold or a hinge in the window, as Android's WindowInfoTracker reports it. iOS and Linux have none.
public struct FoldingFeature: Equatable {
    public enum Orientation: Equatable { case vertical, horizontal }
    public enum State: Equatable { case flat, halfOpened }
    public enum OcclusionType: Equatable { case none, full }
    public var bounds: Rect
    public var orientation: Orientation
    public var state: State
    public var isSeparating: Bool
    public var occlusionType: OcclusionType
    public init(bounds: Rect, orientation: Orientation, state: State = .flat, isSeparating: Bool = false, occlusionType: OcclusionType = .none) {
        self.bounds = bounds; self.orientation = orientation; self.state = state; self.isSeparating = isSeparating; self.occlusionType = occlusionType
    }
}
#endif
