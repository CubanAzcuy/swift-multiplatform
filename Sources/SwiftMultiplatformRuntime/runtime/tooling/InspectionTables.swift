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
// Modified for SwiftMultiplatform: translated to Swift.

/// Collects the compositions below where it is provided.
public final class InspectionTables {
    public private(set) var tables: [any CompositionData] { get { held.compactMap { $0.composition } } set {} }
    private struct Held { weak var composition: Composition? }
    private var held: [Held] = []
    public init() {}
    func add(_ composition: Composition) {
        held.removeAll { $0.composition == nil }
        if !held.contains(where: { $0.composition === composition }) { held.append(Held(composition: composition)) }
    }
}

public let LocalInspectionTables: CompositionLocal<InspectionTables?> = staticCompositionLocalOf { nil }
