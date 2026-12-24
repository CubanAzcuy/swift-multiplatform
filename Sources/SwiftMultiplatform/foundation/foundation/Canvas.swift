/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Canvas(modifier) { drawScope in ... }
public func Canvas(_ modifier: Modifier, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                   onDraw: @escaping (DrawScope) -> Void) {
    Spacer(modifier.drawBehind(file: file, line: line, column: column, onDraw), file: file, line: line, column: column)
}
#endif
