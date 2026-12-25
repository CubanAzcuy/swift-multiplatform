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
// Modified for SwiftMultiplatform: translated to Swift; read from the slot table as it is when asked.

/// The groups of a composition, for tools that look into it.
public protocol CompositionData {
    var compositionGroups: [CompositionGroup] { get }
}

public extension CompositionData {
    var isEmpty: Bool { compositionGroups.isEmpty }
    /// The group with `identity`, at any depth.
    func find(_ identityToFind: AnyObject) -> CompositionGroup? {
        for g in compositionGroups {
            if g.identity === identityToFind { return g }
            if let found = g.find(identityToFind) { return found }
        }
        return nil
    }
}

public struct CompositionGroup: CompositionData {
    public let key: Int
    public let sourceInfo: String?
    public let node: AnyObject?
    /// The group's own slots.
    public let data: [Any]
    /// Stays the same while the group does.
    public let identity: AnyObject?
    public let groupSize: Int
    public let slotsSize: Int
    public let compositionGroups: [CompositionGroup]
}

extension Composition: CompositionData {
    public var compositionGroups: [CompositionGroup] {
        func groups(_ from: Int, _ to: Int, _ data: Int) -> [CompositionGroup] {
            var g = from, d = data, result: [CompositionGroup] = []
            while g < to {
                let size = table.sizes[g], own = table.dataCounts[g]
                let slots = (d..<(d + own)).map { table.slots[$0] }
                result.append(CompositionGroup(
                    key: table.keys[g], sourceInfo: registeredSourceInformation(table.keys[g]),
                    node: table.flags[g].contains(.node) ? slots.first.map { $0 as AnyObject } : nil, data: slots,
                    identity: table.anchor(at: g), groupSize: size, slotsSize: table.dataSizes[g],
                    compositionGroups: groups(g + 1, g + size, d + own)))
                g += size
                d += table.dataSizes[g - size]
            }
            return result
        }
        return groups(0, table.groupsCount, 0)
    }
}
