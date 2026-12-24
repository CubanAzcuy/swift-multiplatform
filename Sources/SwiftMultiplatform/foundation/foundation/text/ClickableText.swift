/*
 * Copyright 2021 The Android Open Source Project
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

/// Text that tells which character was tapped.
@available(*, deprecated, message: "Use Text or BasicText with an AnnotatedString that contains a LinkAnnotation.")
public func ClickableText(_ text: AnnotatedString, _ modifier: Modifier = .empty, style: TextStyle = TextStyle(), softWrap: Bool = true,
                          overflow: TextOverflow = .clip, maxLines: Int = .max, onTextLayout: @escaping (TextLayoutResult) -> Void = { _ in },
                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, onClick: @escaping (Int) -> Void) {
    let layout = remember(file: file, line: line, column: column) { Ref<TextLayoutResult?>() }
    let click = memoLambda(file, line, column &+ 1, onClick)
    BasicText(text, modifier: modifier.pointerInput(ObjectIdentifier(layout)) { scope in
        try await scope.detectTapGestures(onTap: { p in if let l = layout.value { click.fn(l.getOffsetForPosition(p)) } })
    }, style: style, onTextLayout: { layout.value = $0; onTextLayout($0) }, overflow: overflow, softWrap: softWrap, maxLines: maxLines,
       file: file, line: line, column: column &+ 2)
}
#endif
