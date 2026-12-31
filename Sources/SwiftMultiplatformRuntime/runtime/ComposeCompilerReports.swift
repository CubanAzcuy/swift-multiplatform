/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux) || os(WASI)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

/// Compose compiler reports and metrics, gathered at runtime (a macro can't write files).
///
/// Turn on before composing, e.g. in a debug build: `ComposeCompilerReports.isEnabled = true`. Each
/// `@Composable` registers its name, location, kind and parameter names the first time it runs; the
/// first call also classifies each parameter by its runtime value. Then print `report()` (like the
/// Kotlin compiler's composables.txt) and `metrics()` (like module.json).
public enum ComposeCompilerReports {
    public static var isEnabled = false

    public enum Kind: String { case restartable, replaceable, readOnly = "readonly", inline }

    struct Info {
        var name: String
        var location: String
        var kind: Kind
        var params: [String]
        var stability: [String]?
        var skippable = true
    }

    private static var infos: [Int: Info] = [:]
    private static let lock = NSLock()

    /// Called by the `@Composable` expansion when reports or tracing are on.
    public static func register(_ key: Int, _ name: String, _ location: String, kind: Kind, params: [String]) {
        lock.lock(); defer { lock.unlock() }
        registerSourceInformation(key, "\(name) (\(location))")
        if infos[key] == nil { infos[key] = Info(name: name, location: location, kind: kind, params: params, stability: nil) }
    }

    static func observe(_ key: Int, _ params: [Any]) {
        lock.lock(); defer { lock.unlock() }
        guard var info = infos[key], info.stability == nil else { return }
        info.stability = params.map(classify)
        info.skippable = !params.contains { $0 is NonSkippableParameter }
        infos[key] = info
    }

    /// How strong skipping will compare a value.
    static func classify(_ v: Any) -> String {
        if v is LambdaToken { return "lambda" }
        if v is ComposeStable { return "stable" }
        if v is any Equatable { return "stable" }
        if type(of: v) is AnyClass { return "identity" }
        return "unstable"
    }

    public static func reset() {
        lock.lock(); defer { lock.unlock() }
        infos.removeAll()
    }

    /// One line per composable: `restartable skippable fun Card(stable title, lambda onTap) // File.swift:12`.
    /// As with Compose's strong skipping, every restartable function can skip. "unstable" parameters (structs and tuples without `==`) are
    /// compared field by field; an enum with values and no `==` always counts as changed: give it `Equatable`.
    public static func report() -> String {
        lock.lock(); defer { lock.unlock() }
        return infos.values.sorted { $0.location < $1.location }.map { i in
            let kinds = i.stability ?? Array(repeating: "?", count: i.params.count)
            let ps = zip(kinds, i.params).map { "\($0) \($1)" }.joined(separator: ", ")
            var prefix = i.kind.rawValue
            if i.kind == .restartable && i.skippable { prefix += " skippable" }
            return "\(prefix) fun \(i.name)(\(ps)) // \(i.location)"
        }.joined(separator: "\n")
    }

    /// Totals, like the compiler's module metrics.
    public static func metrics() -> [String: Int] {
        lock.lock(); defer { lock.unlock() }
        var m = ["totalComposables": infos.count, "restartableComposables": 0, "skippableComposables": 0,
                 "readonlyComposables": 0, "inlineComposables": 0, "totalParams": 0, "unstableParams": 0,
                 "lambdaParams": 0]
        for i in infos.values {
            let kinds = i.stability ?? []
            m["totalParams", default: 0] += i.params.count
            m["unstableParams", default: 0] += kinds.filter { $0 == "unstable" }.count
            m["lambdaParams", default: 0] += kinds.filter { $0 == "lambda" }.count
            switch i.kind {
            case .restartable:
                m["restartableComposables", default: 0] += 1
                if i.skippable { m["skippableComposables", default: 0] += 1 }
            case .readOnly: m["readonlyComposables", default: 0] += 1
            case .inline, .replaceable: m["inlineComposables", default: 0] += 1
            }
        }
        return m
    }
}

/// Marker for types declared stable with `@Stable` / `@Immutable` (Compose's stability annotations).
public protocol ComposeStable {}
