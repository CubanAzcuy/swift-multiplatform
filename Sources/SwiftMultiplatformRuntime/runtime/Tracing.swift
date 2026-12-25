/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif
#if canImport(os)
import os
#endif

/// Compose's CompositionTracer: one start/end pair per composable body that runs.
/// Install with `Composer.tracer = SignpostCompositionTracer()` and record with Instruments
/// (Points of Interest / os_signpost), or plug in your own.
public protocol CompositionTracer: AnyObject {
    func traceEventStart(key: Int, info: String)
    func traceEventEnd()
}

/// Source information for restart group keys (Compose's `sourceInformation`). The `@Composable`
/// macro registers "Name (File.swift:line)" for each function in debug builds.
private var sourceInfoByKey: [Int: String] = [:]
private let sourceInfoLock = NSLock()

public func registerSourceInformation(_ key: Int, _ info: String) {
    sourceInfoLock.lock(); defer { sourceInfoLock.unlock() }
    sourceInfoByKey[key] = info
}

func registeredSourceInformation(_ key: Int) -> String? {
    sourceInfoLock.lock(); defer { sourceInfoLock.unlock() }
    return sourceInfoByKey[key]
}

func sourceInformation(forKey key: Int) -> String {
    sourceInfoLock.lock(); defer { sourceInfoLock.unlock() }
    return sourceInfoByKey[key] ?? "group \(key)"
}

/// Number of times each composable body ran (by source information), for recomposition counters.
public final class RecompositionCounter: CompositionTracer {
    public private(set) var counts: [String: Int] = [:]
    /// Only bodies that re-ran (not first compositions, not lazy-reuse refills).
    public private(set) var recomposed: [String: Int] = [:]
    private var stack: [String] = []
    /// Unnamed groups (lambdas) are reported with the nearest named scope that ran them.
    func noteRecompose(_ info: String) {
        var name = info
        if info.hasPrefix("group "), let named = stack.last(where: { !$0.hasPrefix("group ") }) { name += " in " + named }
        recomposed[name, default: 0] += 1
    }
    public init() {}
    public func traceEventStart(key: Int, info: String) { counts[info, default: 0] += 1; stack.append(info) }
    public func traceEventEnd() { _ = stack.popLast() }
    public func reset() { counts.removeAll(); recomposed.removeAll() }
}

#if canImport(os)
/// Emits an os_signpost interval per composable body (subsystem "SwiftMultiplatform", category "Composition").
public final class SignpostCompositionTracer: CompositionTracer {
    private let log = OSLog(subsystem: "SwiftMultiplatform", category: "Composition")
    private var ids: [OSSignpostID] = []
    public init() {}
    public func traceEventStart(key: Int, info: String) {
        let id = OSSignpostID(log: log)
        ids.append(id)
        os_signpost(.begin, log: log, name: "Compose", signpostID: id, "%{public}s", info)
    }
    public func traceEventEnd() {
        guard let id = ids.popLast() else { return }
        os_signpost(.end, log: log, name: "Compose", signpostID: id)
    }
}
#endif
