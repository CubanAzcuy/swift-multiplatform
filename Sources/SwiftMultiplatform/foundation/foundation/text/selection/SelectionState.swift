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
// Modified for SwiftMultiplatform: translated to Swift. The texts are read from the container's selection rather than kept; the Saver keeps the anchors.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What a SelectionState asks of the SelectionContainer it is bound to.
protocol SelectionStateHost: AnyObject {
    /// Each selected text with its part that is selected. Read in a composition, it is observed.
    var selectedTexts: [AnnotatedString] { get }
    func selectAll()
    func clearSelection()
    func extendSelectionByWord()
    func getSelectableTexts() -> [AnnotatedString]
    func setSelection(_ range: TextRange)
#if canImport(UIKit)
    /// The selection as a saveable list, with those of the Android side; nil without one.
    var savedSelection: [Int]? { get }
#endif
}

/// Compose's SelectionState: what is selected in one SelectionContainer, and changes to it from code.
public final class SelectionState {
    private let host = mutableStateOf(nil as SelectionStateHost?)
    var manager: SelectionStateHost? {
        get { host.untrackedValue }
        set {
            if host.untrackedValue === newValue { return }
            precondition(newValue == nil || host.untrackedValue == nil, "A SelectionState can only be bound to one SelectionContainer. " +
                "Please use rememberSelectionState() to create a unique state for each container.")
            host.value = newValue
        }
    }

    public init() {}

#if os(Android) || os(Linux)
    /// The container's selection, as it was last: what the Saver keeps.
    var selection: Selection?

    /// Compose's `SelectionState.Saver`. The texts follow from the anchors, so they are not saved.
    public static var Saver: SwiftMultiplatformRuntime.Saver<SelectionState, Any> {
        SwiftMultiplatformRuntime.Saver(save: { state -> Any? in
            guard let s = state.selection else { return nil }
            func words(_ a: Selection.AnchorInfo) -> [Int] { [a.offset, Int(a.selectableId), a.direction == .rtl ? 1 : 0] }
            return words(s.start) + words(s.end) + [s.handlesCrossed ? 1 : 0]
        }, restore: { saved in
            let state = SelectionState()
            if let w = saved as? [Int], w.count == 7 {
                func anchor(_ i: Int) -> Selection.AnchorInfo {
                    .init(direction: w[i + 2] == 1 ? .rtl : .ltr, offset: w[i], selectableId: Int64(w[i + 1]))
                }
                state.selection = Selection(start: anchor(0), end: anchor(3), handlesCrossed: w[6] == 1)
            }
            return state
        })
    }
#endif

#if canImport(UIKit)
    /// A restored selection that its container has not taken yet.
    var restored: [Int]?

    /// Compose's `SelectionState.Saver`. The texts follow from the anchors, so they are not saved.
    public static var Saver: SwiftMultiplatformRuntime.Saver<SelectionState, Any> {
        SwiftMultiplatformRuntime.Saver(save: { state -> Any? in
            state.host.untrackedValue?.savedSelection ?? state.restored
        }, restore: { saved in
            let state = SelectionState()
            if let w = saved as? [Int], w.count == 7 { state.restored = w }
            return state
        })
    }
#endif

    public var selectedTexts: [AnnotatedString] { host.value?.selectedTexts ?? [] }
    public func selectAll() { manager?.selectAll() }
    public func clear() { manager?.clearSelection() }
    public func extendSelectionByWord() { manager?.extendSelectionByWord() }
    public func getSelectableTexts() -> [AnnotatedString] { manager?.getSelectableTexts() ?? [] }
    /// Selects the characters in `range`, counted through the selectable texts one after the other.
    public func select(_ range: TextRange) { manager?.setSelection(range) }

    /// Where `offset`, counted through texts of these lengths, lands: the text and the place in it.
    static func anchor(forGlobalOffset offset: Int, lengths: [Int]) -> (index: Int, offset: Int)? {
        var running = 0
        for (i, length) in lengths.enumerated() {
            if offset >= running && offset <= running + length { return (i, offset - running) }
            running += length
        }
        return nil
    }
}

/// Compose's `rememberSelectionState()`.
public func rememberSelectionState(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> SelectionState {
    rememberSaveable(saver: SelectionState.Saver, file: file, line: line, column: column) { SelectionState() }
}
#endif
