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
// Modified for SwiftMultiplatform: translated to Swift. Our keys are call sites, so a frame is a restart scope with the `Name (File.swift:line)` the `@Composable` macro registered for it.

/// The composables around a place, the innermost first.
public struct ComposeStackTrace: CustomStringConvertible, Sendable {
    public let frames: [ComposeStackTraceFrame]
    public var hasSourceInformation: Bool { frames.contains { $0.sourceInfo != nil } }
    public var description: String {
        frames.map { "\tat \($0.sourceInfo ?? "group \($0.groupKey)")" }.joined(separator: "\n")
    }
}

public struct ComposeStackTraceFrame: Sendable {
    public let groupKey: Int
    public let sourceInfo: String?

    /// nil when traces are off.
    static func of(_ key: Int) -> ComposeStackTraceFrame? {
        let mode = Composer.diagnosticStackTraceMode
        if mode == .None { return nil }
        return ComposeStackTraceFrame(groupKey: key, sourceInfo: mode == .SourceInformation ? registeredSourceInformation(key) : nil)
    }
}

/// What the stack traces of errors in the composition carry.
public struct ComposeStackTraceMode: Equatable, Sendable {
    private let value: Int
    /// No traces.
    public static let None = ComposeStackTraceMode(value: 0)
    /// The keys of the groups around the error.
    public static let GroupKeys = ComposeStackTraceMode(value: 1)
    /// Names and source lines too.
    public static let SourceInformation = ComposeStackTraceMode(value: 2)
    /// Compose's: `GroupKeys` in a minified build, which there is none of here.
    public static let Auto = ComposeStackTraceMode.None
}
