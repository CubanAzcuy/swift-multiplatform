/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Foundation has an UndoManager of its own, so this one is ComposeUndoManager.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Undo and redo stacks that hold `capacity` operations between them.
struct ComposeUndoManager<T> {
    private(set) var undoStack: [T], redoStack: [T]
    private let capacity: Int
    init(initialUndoStack: [T] = [], initialRedoStack: [T] = [], capacity: Int = 100) {
        precondition(capacity >= 0, "Capacity must be a positive integer")
        precondition(initialRedoStack.count + initialUndoStack.count <= capacity,
                     "Initial list of undo and redo operations have a size greater than the given capacity.")
        undoStack = initialUndoStack; redoStack = initialRedoStack; self.capacity = capacity
    }
    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }
    var size: Int { undoStack.count + redoStack.count }
    mutating func record(_ undoableAction: T) {
        redoStack = []
        while size > capacity - 1 && !undoStack.isEmpty { undoStack.removeFirst() }
        undoStack.append(undoableAction)
    }
    mutating func undo() -> T {
        precondition(canUndo, "It's an error to call undo while there is nothing to undo.")
        let op = undoStack.removeLast(); redoStack.append(op); return op
    }
    mutating func redo() -> T {
        precondition(canRedo, "It's an error to call redo while there is nothing to redo.")
        let op = redoStack.removeLast(); undoStack.append(op); return op
    }
    mutating func clearHistory() { undoStack = []; redoStack = [] }
}
#endif
