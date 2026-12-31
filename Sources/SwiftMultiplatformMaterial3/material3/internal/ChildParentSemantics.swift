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
// Modified for SwiftMultiplatform: the same job done with a composition local: the original walks the node tree. The children that
// are composed are counted: while there is one, the parent doesn't apply them itself.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// Semantics a container gives to the buttons inside it, such as a toolbar's "collapse" action.
let LocalParentSemantics = compositionLocalOf { ParentSemantics() }
struct ParentSemantics { var properties: ((SemanticsPropertyReceiver) -> Void)?; var consumed: Ref<Int>? }

extension Modifier {
    /// Compose's parentSemantics: a node of its own that merges what is inside, for when no child takes the properties.
    __consuming func parentSemantics(_ consumed: Ref<Int>, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ properties: @escaping (SemanticsPropertyReceiver) -> Void) -> Modifier {
        semantics(mergeDescendants: true, file: file, line: line, column: column) { if consumed.value == 0 { properties($0) } }
    }
    __consuming func childSemantics(file: StaticString, line: UInt, column: UInt) -> Modifier {
        let parent = LocalParentSemantics.current
        guard let p = parent.properties else { return self }
        if let consumed = parent.consumed {
            DisposableEffect(ObjectIdentifier(consumed), file: file, line: line, column: column &+ 4096) {
                consumed.value += 1
                return { consumed.value -= 1 }
            }
        }
        return semantics(file: file, line: line, column: column, p)
    }
}
#endif
