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
// Modified for SwiftMultiplatform: translated to Swift (with AndroidTrace.android.kt): signposts on Apple platforms, android.os.Trace's NDK calls on Android; nothing on Linux.
#if canImport(UIKit)
import os
#elseif os(Android)
import SwiftMultiplatformFoundation
import Android
#elseif os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

#if canImport(UIKit)
private let traceSignposter = OSSignposter(subsystem: "dev.swiftmultiplatform", category: .pointsOfInterest)

/// Wraps `block` in an interval that Instruments shows under `sectionName`.
public func trace<T>(_ sectionName: String, _ block: () throws -> T) rethrows -> T {
    guard traceSignposter.isEnabled else { return try block() }
    let state = traceSignposter.beginInterval("trace", id: traceSignposter.makeSignpostID(), "\(sectionName, privacy: .public)")
    defer { traceSignposter.endInterval("trace", state) }
    return try block()
}

/// A counter's value at this moment.
public func traceValue(_ tag: String, _ value: Int64) {
    traceSignposter.emitEvent("traceValue", "\(tag, privacy: .public)=\(value)")
}
#elseif os(Android)
// The NDK's trace calls, asked for by name: ATrace_setCounter is there from Android 10.
private let traceLibrary = dlopen("libandroid.so", RTLD_NOW)
private let traceBegin = dlsym(traceLibrary, "ATrace_beginSection").map { unsafeBitCast($0, to: (@convention(c) (UnsafePointer<CChar>) -> Void).self) }
private let traceEnd = dlsym(traceLibrary, "ATrace_endSection").map { unsafeBitCast($0, to: (@convention(c) () -> Void).self) }
private let traceCounter = dlsym(traceLibrary, "ATrace_setCounter").map { unsafeBitCast($0, to: (@convention(c) (UnsafePointer<CChar>, Int64) -> Void).self) }

public func trace<T>(_ sectionName: String, _ block: () throws -> T) rethrows -> T {
    sectionName.withCString { traceBegin?($0) }
    defer { traceEnd?() }
    return try block()
}

public func traceValue(_ tag: String, _ value: Int64) {
    tag.withCString { traceCounter?($0, value) }
}
#else
public func trace<T>(_ sectionName: String, _ block: () throws -> T) rethrows -> T { try block() }
public func traceValue(_ tag: String, _ value: Int64) {}
#endif
#endif
