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
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

enum KeyCommand: CaseIterable {
    case LEFT_CHAR, RIGHT_CHAR, RIGHT_WORD, LEFT_WORD, NEXT_PARAGRAPH, PREV_PARAGRAPH, LINE_START, LINE_END, LINE_LEFT, LINE_RIGHT
    case UP, DOWN, CENTER, PAGE_UP, PAGE_DOWN, HOME, END
    case COPY, PASTE, CUT, DELETE_PREV_CHAR, DELETE_NEXT_CHAR, DELETE_PREV_WORD, DELETE_NEXT_WORD, DELETE_FROM_LINE_START, DELETE_TO_LINE_END
    case SELECT_ALL, SELECT_LEFT_CHAR, SELECT_RIGHT_CHAR, SELECT_UP, SELECT_DOWN, SELECT_PAGE_UP, SELECT_PAGE_DOWN, SELECT_HOME, SELECT_END
    case SELECT_LEFT_WORD, SELECT_RIGHT_WORD, SELECT_NEXT_PARAGRAPH, SELECT_PREV_PARAGRAPH, SELECT_LINE_START, SELECT_LINE_END
    case SELECT_LINE_LEFT, SELECT_LINE_RIGHT, DESELECT, NEW_LINE, TAB, UNDO, REDO, CHARACTER_PALETTE

    var editsText: Bool {
        switch self {
        case .PASTE, .CUT, .DELETE_PREV_CHAR, .DELETE_NEXT_CHAR, .DELETE_PREV_WORD, .DELETE_NEXT_WORD, .DELETE_FROM_LINE_START,
             .DELETE_TO_LINE_END, .NEW_LINE, .TAB, .UNDO, .REDO, .CHARACTER_PALETTE: return true
        default: return false
        }
    }
}
#endif
