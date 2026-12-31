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
// Modified for SwiftMultiplatform: translated to Swift. DpSize is CGSize.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// A vertical handle for dragging between panes. Its size, colour and shape change while pressed or dragged.
public func VerticalDragHandle(_ modifier: Modifier = .empty, sizes: DragHandleSizes? = nil, colors: DragHandleColors? = nil,
                               shapes: DragHandleShapes? = nil, interactionSource: MutableInteractionSource? = nil,
                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [modifier, sizes as Any, colors as Any, shapes as Any, interactionSource as Any]) {
        let sizes = sizes ?? VerticalDragHandleDefaults.sizes()
        let colors = colors ?? VerticalDragHandleDefaults.colors()
        let shapes = shapes ?? VerticalDragHandleDefaults.shapes()
        let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }
        let source = interactionSource ?? own
        let dragged = source.collectIsDraggedAsState()
        let pressed = remember(file: file, line: line, column: column) { mutableStateOf(false) }
        Box(modifier
            .minimumInteractiveComponentSize(file: file, line: line, column: column)
            .hoverable(source)
            .pointerInput(ObjectIdentifier(source)) { scope in
                try await scope.awaitEachGesture { scope in
                    _ = try await scope.awaitFirstDown(pass: .initial)
                    pressed.value = true
                    defer { pressed.value = false }
                    _ = try await scope.waitForUpOrCancellation(pass: .initial)
                }
            }
            .graphicsLayer(file: file, line: line, column: column) { g in
                g.shape = dragged.value ? shapes.draggedShape : pressed.value ? shapes.pressedShape : shapes.shape
                g.clip = true
            }
            .layout(file: file, line: line, column: column) { measurable, _ in
                let size = dragged.value ? sizes.draggedSize : pressed.value ? sizes.pressedSize : sizes.size
                let placeable = measurable.measure(.fixed(width: PixelGrid.round(size.width), height: PixelGrid.round(size.height)))
                return layout(placeable.width, placeable.height) { _ in placeable.placeRelative(x: 0, y: 0) }
            }
            .drawBehind(file: file, line: line, column: column) { scope in
                scope.drawRect(dragged.value ? colors.draggedColor : pressed.value ? colors.pressedColor : colors.color)
            }
            .indication(source, ripple()),
            file: file, line: line, column: column)
    }
}

public struct DragHandleColors: Equatable {
    public let color: Color, pressedColor: Color, draggedColor: Color
    public init(color: Color, pressedColor: Color, draggedColor: Color) {
        self.color = color; self.pressedColor = pressedColor; self.draggedColor = draggedColor
    }
}

public struct DragHandleShapes: Equatable {
    public let shape: Shape, pressedShape: Shape, draggedShape: Shape
    public init(shape: Shape, pressedShape: Shape, draggedShape: Shape) {
        self.shape = shape; self.pressedShape = pressedShape; self.draggedShape = draggedShape
    }
}

public struct DragHandleSizes: Equatable {
    public let size: CGSize, pressedSize: CGSize, draggedSize: CGSize
    public init(size: CGSize, pressedSize: CGSize, draggedSize: CGSize) {
        self.size = size; self.pressedSize = pressedSize; self.draggedSize = draggedSize
    }
}

public enum VerticalDragHandleDefaults {
    public static func colors(color: Color? = nil, pressedColor: Color? = nil, draggedColor: Color? = nil) -> DragHandleColors {
        let s = LocalMaterialColorScheme.current
        return DragHandleColors(color: color ?? DragHandleTokens.color(s), pressedColor: pressedColor ?? DragHandleTokens.pressedColor(s),
                                draggedColor: draggedColor ?? DragHandleTokens.draggedColor(s))
    }
    public static func shapes(shape: Shape? = nil, pressedShape: Shape? = nil, draggedShape: Shape? = nil) -> DragHandleShapes {
        let s = LocalMaterialShapes.current
        return DragHandleShapes(shape: shape ?? DragHandleTokens.shape(s), pressedShape: pressedShape ?? DragHandleTokens.pressedShape(s),
                                draggedShape: draggedShape ?? DragHandleTokens.draggedShape(s))
    }
    public static func sizes(size: CGSize? = nil, pressedSize: CGSize? = nil, draggedSize: CGSize? = nil) -> DragHandleSizes {
        DragHandleSizes(size: size ?? CGSize(width: DragHandleTokens.width, height: DragHandleTokens.height),
                        pressedSize: pressedSize ?? CGSize(width: DragHandleTokens.pressedWidth, height: DragHandleTokens.pressedHeight),
                        draggedSize: draggedSize ?? CGSize(width: DragHandleTokens.draggedWidth, height: DragHandleTokens.draggedHeight))
    }
}
#endif
