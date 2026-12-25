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
// Modified for SwiftMultiplatform: translated to Swift.

/// Hears of the snapshots of the process.
public protocol SnapshotObserver: AnyObject {
    /// Observers to give the snapshot that is about to be made.
    func onPreCreate(_ parent: Snapshot?, readonly: Bool) -> SnapshotInstanceObservers?
    func onCreated(_ snapshot: Snapshot, _ parent: Snapshot?, _ observers: SnapshotInstanceObservers?)
    func onPreDispose(_ snapshot: Snapshot)
    func onApplied(_ snapshot: Snapshot, _ changed: [StateObject])
}

public extension SnapshotObserver {
    func onPreCreate(_ parent: Snapshot?, readonly: Bool) -> SnapshotInstanceObservers? { nil }
    func onCreated(_ snapshot: Snapshot, _ parent: Snapshot?, _ observers: SnapshotInstanceObservers?) {}
    func onPreDispose(_ snapshot: Snapshot) {}
    func onApplied(_ snapshot: Snapshot, _ changed: [StateObject]) {}
}

public struct SnapshotInstanceObservers {
    public let readObserver: ((StateObject) -> Void)?
    public let writeObserver: ((StateObject) -> Void)?
    public init(readObserver: ((StateObject) -> Void)? = nil, writeObserver: ((StateObject) -> Void)? = nil) {
        self.readObserver = readObserver
        self.writeObserver = writeObserver
    }
}

public extension Snapshot {
    static func observeSnapshots(_ snapshotObserver: SnapshotObserver) -> ApplyObserverHandle {
        SnapshotEngine.addObserver(snapshotObserver)
    }
}
