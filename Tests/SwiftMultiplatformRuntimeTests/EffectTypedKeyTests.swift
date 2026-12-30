/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
import XCTest
@testable import SwiftMultiplatformRuntime

/// The keyed effects with one to three typed keys run when the variadic ones do.
final class EffectTypedKeyTests: XCTestCase {
    private typealias Keys = (Int, Double, String?)

    private final class Log { var events: [String] = [] }

    /// Equal, then one key changes at a time; NaN stays, nil stays.
    private let sequence: [Keys] = [(1, .nan, nil), (1, .nan, nil), (2, .nan, nil), (2, 0, nil), (2, -0.0, nil), (2, -0.0, "a"),
                                    (2, -0.0, "a"), (2, -0.0, nil), (2, .nan, nil)]

    /// One composition, a pass per element; returns what happened in each pass, and at the end.
    private func run(_ content: @escaping (Keys, Log) -> Void) -> [[String]] {
        let root = TNode("root"), recomposer = Recomposer(), log = Log()
        let composition = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
        let pass = mutableStateOf(0), keys = sequence
        var passes: [[String]] = []
        composition.setContent { content(keys[pass.value], log) }
        for i in keys.indices {
            if i > 0 {
                pass.value = i
                Snapshot.sendApplyNotifications()
                recomposer.performRecompose()
            }
            RunLoop.main.run(until: Date().addingTimeInterval(0.02))
            passes.append(log.events)
            log.events = []
        }
        composition.dispose()
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        passes.append(log.events)
        return passes
    }

    // The fourth key never changes: it only picks the variadic form.

    private func disposable(_ count: Int, typed: Bool) -> [[String]] {
        run { k, log in
            let effect = { () -> (() -> Void) in
                log.events.append("run \(k)")
                return { log.events.append("dispose \(k)") }
            }
            switch (count, typed) {
            case (1, true): DisposableEffect(k.0, effect: effect)
            case (2, true): DisposableEffect(k.0, k.1, effect: effect)
            case (3, true): DisposableEffect(k.0, k.1, k.2, effect: effect)
            case (1, false): DisposableEffect(k.0, 0, 0, 0, effect: effect)
            case (2, false): DisposableEffect(k.0, k.1, 0, 0, effect: effect)
            default: DisposableEffect(k.0, k.1, k.2, 0, effect: effect)
            }
        }
    }

    private func side(_ count: Int, typed: Bool) -> [[String]] {
        run { k, log in
            let effect = { log.events.append("run \(k)") }
            switch (count, typed) {
            case (1, true): SideEffect(k.0, effect: effect)
            case (2, true): SideEffect(k.0, k.1, effect: effect)
            case (3, true): SideEffect(k.0, k.1, k.2, effect: effect)
            case (1, false): SideEffect(k.0, 0, 0, 0, effect: effect)
            case (2, false): SideEffect(k.0, k.1, 0, 0, effect: effect)
            default: SideEffect(k.0, k.1, k.2, 0, effect: effect)
            }
        }
    }

    private func launched(_ count: Int, typed: Bool) -> [[String]] {
        run { k, log in
            let block: @MainActor (FrameClock) async -> Void = { _ in
                log.events.append("run \(k)")
                do { try await Task.sleep(nanoseconds: 60_000_000_000) } catch { log.events.append("cancel \(k)") }
            }
            switch (count, typed) {
            case (1, true): LaunchedEffect(k.0, block: block)
            case (2, true): LaunchedEffect(k.0, k.1, block: block)
            case (3, true): LaunchedEffect(k.0, k.1, k.2, block: block)
            case (1, false): LaunchedEffect(k.0, 0, 0, 0, block: block)
            case (2, false): LaunchedEffect(k.0, k.1, 0, 0, block: block)
            default: LaunchedEffect(k.0, k.1, k.2, 0, block: block)
            }
        }
    }

    /// The passes in which each number of keys sees a change.
    private let changes = [1: [0, 2], 2: [0, 2, 3, 8], 3: [0, 2, 3, 5, 7, 8]]

    private func ran(_ passes: [[String]]) -> [Int] {
        passes.indices.filter { passes[$0].contains { $0.hasPrefix("run") } }
    }

    func testDisposableEffect() {
        for count in 1...3 {
            let typed = disposable(count, typed: true)
            XCTAssertEqual(typed, disposable(count, typed: false), "\(count) keys")
            XCTAssertEqual(ran(typed), changes[count], "\(count) keys")
            XCTAssertEqual(typed.joined().filter { $0.hasPrefix("dispose") }.count, changes[count]!.count, "\(count) keys")
        }
    }

    func testSideEffect() {
        for count in 1...3 {
            let typed = side(count, typed: true)
            XCTAssertEqual(typed, side(count, typed: false), "\(count) keys")
            XCTAssertEqual(ran(typed), changes[count], "\(count) keys")
        }
    }

    #if !os(WASI)   // wasm: under WasmKit the executor sits out a long sleep before it runs what would cancel it
    func testLaunchedEffect() {
        for count in 1...3 {
            // The old task hears of its cancel and the new one starts in an order of the main queue's.
            let typed = launched(count, typed: true).map { $0.sorted() }
            XCTAssertEqual(typed, launched(count, typed: false).map { $0.sorted() }, "\(count) keys")
            XCTAssertEqual(ran(typed), changes[count], "\(count) keys")
            XCTAssertEqual(typed.joined().filter { $0.hasPrefix("cancel") }.count, changes[count]!.count, "\(count) keys")
        }
    }
    #endif

    /// Keys as call sites write them: a constant, an erased key, an optional.
    func testOtherKeys() {
        let passes = run { _, log in
            let none: Int? = nil
            SideEffect(true) { log.events.append("true") }
            SideEffect(AnyHashable("a")) { log.events.append("erased") }
            SideEffect(none) { log.events.append("nil") }
            SideEffect("a", none, Optional(1.5)) { log.events.append("mixed") }
            DisposableEffect(true) { {} }
            LaunchedEffect(true) { _ in }
        }
        XCTAssertEqual(passes[0], ["true", "erased", "nil", "mixed"])
        XCTAssertTrue(passes.dropFirst().joined().isEmpty)
    }
}
