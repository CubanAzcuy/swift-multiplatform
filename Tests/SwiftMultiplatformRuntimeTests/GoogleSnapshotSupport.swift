/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's SnapshotTests.kt.
// What Google's snapshot tests share (changesOf, observeChanges, readsOf, atomic, snapshot).
import XCTest
@testable import SwiftMultiplatformRuntime

func takeSnapshot(_ readObserver: ((StateObject) -> Void)? = nil) -> Snapshot { Snapshot.takeSnapshot(readObserver: readObserver) }
func takeMutableSnapshot(_ readObserver: ((StateObject) -> Void)? = nil,
                         writeObserver: ((StateObject) -> Void)? = nil) -> MutableSnapshot {
    Snapshot.takeMutableSnapshot(readObserver: readObserver, writeObserver: writeObserver)
}

func changesOf(_ state: StateObject, _ block: () throws -> Void) rethrows -> Int {
    var changes = 0
    let observer = Snapshot.registerApplyObserver { states, _ in
        if states.contains(ObjectIdentifier(state)) { changes += 1 }
    }
    defer { observer.dispose() }
    try block()
    Snapshot.sendApplyNotifications()
    return changes
}

func observeChanges(_ snapshot: Snapshot, _ block: () throws -> Void) rethrows -> Set<ObjectIdentifier> {
    var changes = Set<ObjectIdentifier>()
    let observer = Snapshot.registerApplyObserver { states, changed in
        if changed === snapshot { changes = states }
    }
    defer { observer.dispose() }
    try block()
    Snapshot.sendApplyNotifications()
    return changes
}

func readsOf(_ block: () -> Void) -> Int {
    var reads = 0
    let snapshot = takeSnapshot { _ in reads += 1 }
    defer { snapshot.dispose() }
    snapshot.enter(block)
    return reads
}

@discardableResult
func atomic<T>(_ block: () throws -> T) throws -> T {
    let snapshot = takeMutableSnapshot()
    defer { snapshot.dispose() }
    let result = try snapshot.enter(block)
    try snapshot.apply().check()
    return result
}

func snapshot(_ block: () -> Void) -> MutableSnapshot {
    let snapshot = takeMutableSnapshot()
    snapshot.enter(block)
    return snapshot
}
