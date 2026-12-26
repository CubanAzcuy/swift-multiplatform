/*
 * Copyright 2019 The Android Open Source Project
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
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

func getSelectionHandleCoordinates(_ l: TextLayoutResult, offset: Int, isStart: Bool, areHandlesCrossed: Bool) -> CGPoint? {
    let line = l.getLineForOffset(offset)
    guard line < l.lineCount else { return nil }
    // Android's primary or secondary horizontal, by the run of the selected character next to the handle (as the text field asks).
    let before = !(isStart != areHandlesCrossed)
    #if os(Android) || os(Linux)
    let x = min(max(l.getHandleHorizontal(offset, before: before), 0), l.size.width)
    #else
    // getHorizontalPosition: primary where the run of that character goes as the paragraph does.
    let primary = l.getBidiRunDirection(before ? max(offset - 1, 0) : offset) == l.getParagraphDirection(offset)
    let x = min(max(l.getHorizontalPosition(offset, usePrimaryDirection: primary), 0), l.size.width)
    #endif
    let y = min(max(l.getLineBottom(line), 0), l.size.height)
    return CGPoint(x: x, y: y)
}
#endif
