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
// Modified for SwiftMultiplatform: translated to Swift: an `Error` cannot carry a suppressed one, so the trace is asked for.

/// Where in the composition a node is: for an error that happens in layout or draw.
public struct CompositionErrorContext {
    weak var composition: Composition?
    /// nil if the node is not in this composition.
    public func composeStackTrace(for composeNode: AnyObject) -> ComposeStackTrace? { composition?.stackTrace(for: composeNode) }
}

/// Read while composing, the context of that composition, unless one is provided.
public let LocalCompositionErrorContext: CompositionLocal<CompositionErrorContext?> = compositionLocalWithComputedDefaultOf { _ in
    Composer.current?.errorContext
}

extension Composition {
    func stackTrace(for node: AnyObject) -> ComposeStackTrace? {
        if Composer.diagnosticStackTraceMode == .None { return nil }
        var around: [(end: Int, frame: ComposeStackTraceFrame?)] = []
        var data = 0
        for g in 0..<table.groupsCount {
            while let last = around.last, last.end <= g { around.removeLast() }
            let restart = table.flags[g].contains(.restart)
            let key = table.keys[g]
            around.append((g + table.sizes[g], restart ? ComposeStackTraceFrame.of(key) : nil))
            if table.flags[g].contains(.node), table.dataCounts[g] > 0, table.slots[data] as AnyObject === node {
                return ComposeStackTrace(frames: around.reversed().compactMap(\.frame))
            }
            data += table.dataCounts[g]
        }
        return nil
    }
}
