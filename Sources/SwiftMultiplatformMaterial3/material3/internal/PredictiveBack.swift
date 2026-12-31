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
// Modified for SwiftMultiplatform: translated to Swift. BackHandler and PredictiveBackHandler are the ones in activity-compose.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform

private let PredictiveBackEasing = CubicBezierEasing(0.1, 0.1, 0, 1)

enum PredictiveBack {
    static func transform(_ progress: Float) -> Float { PredictiveBackEasing.transform(progress) }
    /// The scale that takes up to `most` off a side of `size`, at `progress`.
    static func shrink(_ size: CGFloat, _ most: CGFloat, _ progress: CGFloat) -> CGFloat { size == 0 ? 1 : 1 - min(most, size) * progress / size }
}

/// A layer's size, for the scales above: a graphicsLayer block is not told it.
final class LayerSize { var value = CGSize.zero }
extension Modifier {
    __consuming func measured(_ size: LayerSize, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        onSizeChanged(file: file, line: line, column: column) { size.value = $0 }
    }
}
#endif
