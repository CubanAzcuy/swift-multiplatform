/*
 * Copyright 2019 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift: os_signpost on Apple while a `Composer.tracer` is set, android.os.Trace's NDK form on Android while a trace is recorded.
#if os(Android)
import Android
#elseif canImport(os)
import os
#endif

#if os(Android)
private struct ATrace: @unchecked Sendable {
    let isEnabled: (@convention(c) () -> Bool)?
    let begin: (@convention(c) (UnsafePointer<CChar>) -> Void)?
    let end: (@convention(c) () -> Void)?
    init() {
        let library = dlopen("libandroid.so", RTLD_NOW)
        isEnabled = dlsym(library, "ATrace_isEnabled").map { unsafeBitCast($0, to: (@convention(c) () -> Bool).self) }
        begin = dlsym(library, "ATrace_beginSection").map { unsafeBitCast($0, to: (@convention(c) (UnsafePointer<CChar>) -> Void).self) }
        end = dlsym(library, "ATrace_endSection").map { unsafeBitCast($0, to: (@convention(c) () -> Void).self) }
    }
}
private let atrace = ATrace()

/// A section around `block` in a recorded trace.
@inline(__always)
func trace<T>(_ sectionName: StaticString, _ block: () throws -> T) rethrows -> T {
    guard atrace.isEnabled?() == true else { return try block() }
    sectionName.withUTF8Buffer { $0.withMemoryRebound(to: CChar.self) { atrace.begin?($0.baseAddress!) } }
    defer { atrace.end?() }
    return try block()
}
#elseif canImport(os)
private let traceLog = OSLog(subsystem: "SwiftMultiplatform", category: "Composition")

/// A section around `block`, only while tracing is on (`Composer.tracer`).
@inline(__always)
func trace<T>(_ sectionName: StaticString, _ block: () throws -> T) rethrows -> T {
    guard Composer.tracer != nil else { return try block() }
    let id = OSSignpostID(log: traceLog)
    os_signpost(.begin, log: traceLog, name: sectionName, signpostID: id)
    defer { os_signpost(.end, log: traceLog, name: sectionName, signpostID: id) }
    return try block()
}
#else
@inline(__always)
func trace<T>(_ sectionName: StaticString, _ block: () throws -> T) rethrows -> T { try block() }
#endif

#if os(Android)
/// A section per composable body in the system trace (Perfetto, the Android Studio profiler): `Composer.tracer = SystemTraceCompositionTracer()`.
public final class SystemTraceCompositionTracer: CompositionTracer {
    public init() {}
    public func traceEventStart(key: Int, info: String) { info.withCString { atrace.begin?($0) } }
    public func traceEventEnd() { atrace.end?() }
}
#endif
