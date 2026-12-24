/*
 * Copyright 2025 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Points where the original has whole pixels; onPositionCalculated is left out.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

final class ContextMenuPopupPositionProvider: PopupPositionProvider {
    let anchorPosition: CGPoint
    init(_ anchorPosition: CGPoint) { self.anchorPosition = anchorPosition }
    func calculatePosition(anchorBounds: CGRect, windowSize: CGSize, layoutDirection: LayoutDirection, popupContentSize: CGSize) -> CGPoint {
        CGPoint(x: alignPopupAxis(position: anchorBounds.minX + anchorPosition.x, popupLength: popupContentSize.width,
                                  windowLength: windowSize.width, closeAffinity: layoutDirection == .ltr),
                y: alignPopupAxis(position: anchorBounds.minY + anchorPosition.y, popupLength: popupContentSize.height,
                                  windowLength: windowSize.height))
    }
}

func alignPopupAxis(position: CGFloat, popupLength: CGFloat, windowLength: CGFloat, closeAffinity: Bool = true) -> CGFloat {
    func fitsBeforeStart(_ close: Bool) -> Bool { close ? popupLength <= position : windowLength - popupLength > position }
    func startToPosition(_ close: Bool) -> CGFloat { close ? position : position - popupLength }
    func startEdges(_ close: Bool) -> CGFloat { close ? 0 : windowLength - popupLength }
    if popupLength >= windowLength { return startEdges(closeAffinity) }
    if fitsBeforeStart(!closeAffinity) { return startToPosition(closeAffinity) }
    if fitsBeforeStart(closeAffinity) { return startToPosition(!closeAffinity) }
    return startEdges(!closeAffinity)
}
#endif
