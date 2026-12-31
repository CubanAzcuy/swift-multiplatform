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
// Modified for SwiftMultiplatform: translated to Swift. maskClip and maskBorder are Modifier functions taking the scope.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// Receiver of a carousel item's content.
public protocol CarouselItemScope: AnyObject {
    /// The item's size and mask, updated on every scroll. Reading it while composing recomposes on every
    /// change, so read it while drawing.
    var carouselItemDrawInfo: CarouselItemDrawInfo { get }
}

public extension CarouselItemScope {
    /// `shape` as a generic shape whose bounds are the item's mask in the main axis and its size in the other.
    func rememberMaskShape(_ shape: Shape, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Shape {
        let info = carouselItemDrawInfo
        return remember(ObjectIdentifier(info), "\(shape)", file: file, line: line, column: column) {
            GenericShape { path, size, direction in
                let rect = info.maskRect.intersection(CGRect(origin: .zero, size: size))
                if rect.isNull || rect.isEmpty { return }
                path.addPath(shape.createOutline(size: rect.size, layoutDirection: direction).path)
                path.translate(rect.origin)
            }
        }
    }
}

public extension Modifier {
    /// Clips to `shape`, following the item's mask (`scope` is the carousel item's scope).
    __consuming func maskClip(_ scope: CarouselItemScope, _ shape: Shape, file: StaticString = #fileID, line: UInt = #line,
                  column: UInt = #column) -> Modifier {
        clip(scope.rememberMaskShape(shape, file: file, line: line, column: column))
    }
    /// Draws `border` in `shape`, following the item's mask.
    __consuming func maskBorder(_ scope: CarouselItemScope, _ border: BorderStroke, _ shape: Shape, file: StaticString = #fileID,
                    line: UInt = #line, column: UInt = #column) -> Modifier {
        self.border(border.width, border.brush, shape: scope.rememberMaskShape(shape, file: file, line: line, column: column))
    }
}

final class CarouselItemScopeImpl: CarouselItemScope {
    let carouselItemDrawInfo: CarouselItemDrawInfo
    init(_ info: CarouselItemDrawInfo) { carouselItemDrawInfo = info }
}
#endif
