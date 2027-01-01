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
// Modified for SwiftMultiplatform: translated to Swift; hinge bounds are in dp.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif

/// How a foldable is held, and where its hinges are.
public struct Posture: Equatable, CustomStringConvertible {
    public let isTabletop: Bool
    public let hingeList: [HingeInfo]
    public init(isTabletop: Bool = false, hingeList: [HingeInfo] = []) { self.isTabletop = isTabletop; self.hingeList = hingeList }
    public var description: String { "Posture(isTabletop=\(isTabletop), hinges=[\(hingeList.map(\.description).joined(separator: ", "))])" }

    public var separatingVerticalHingeBounds: [Rect] { getBounds { $0.isVertical && $0.isSeparating } }
    public var occludingVerticalHingeBounds: [Rect] { getBounds { $0.isVertical && $0.isOccluding } }
    public var allVerticalHingeBounds: [Rect] { getBounds { $0.isVertical } }
    public var separatingHorizontalHingeBounds: [Rect] { getBounds { !$0.isVertical && $0.isSeparating } }
    public var occludingHorizontalHingeBounds: [Rect] { getBounds { !$0.isVertical && $0.isOccluding } }
    public var allHorizontalHingeBounds: [Rect] { getBounds { !$0.isVertical } }
    private func getBounds(_ predicate: (HingeInfo) -> Bool) -> [Rect] { hingeList.compactMap { predicate($0) ? $0.bounds : nil } }
}

public struct HingeInfo: Equatable, CustomStringConvertible {
    public let bounds: Rect
    public let isFlat: Bool
    public let isVertical: Bool
    public let isSeparating: Bool
    public let isOccluding: Bool
    public init(bounds: Rect, isFlat: Bool, isVertical: Bool, isSeparating: Bool, isOccluding: Bool) {
        self.bounds = bounds; self.isFlat = isFlat; self.isVertical = isVertical; self.isSeparating = isSeparating; self.isOccluding = isOccluding
    }
    public var description: String {
        "HingeInfo(bounds=\(bounds), isFlat=\(isFlat), isVertical=\(isVertical), isSeparating=\(isSeparating), isOccluding=\(isOccluding))"
    }
}

/// The posture the window's folding features make.
public func calculatePosture(_ foldingFeatures: [FoldingFeature]) -> Posture {
    var isTableTop = false
    var hingeList: [HingeInfo] = []
    for f in foldingFeatures {
        if f.orientation == .horizontal && f.state == .halfOpened { isTableTop = true }
        hingeList.append(HingeInfo(bounds: f.bounds, isFlat: f.state == .flat, isVertical: f.orientation == .vertical,
                                   isSeparating: f.isSeparating, isOccluding: f.occlusionType == .full))
    }
    return Posture(isTabletop: isTableTop, hingeList: hingeList)
}
#endif
