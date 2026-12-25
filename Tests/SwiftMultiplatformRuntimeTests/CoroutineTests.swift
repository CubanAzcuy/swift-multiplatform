import XCTest
@testable import SwiftMultiplatformRuntime

/// Synchronous on purpose: `Thread.isMainThread` can't be read directly in an async closure.
private func isOnMainThread() -> Bool { Thread.isMainThread }

/// kotlinx.coroutines vocabulary on Swift concurrency (runtime/Coroutines.swift).
@MainActor
final class CoroutineTests: XCTestCase {
    func testWithContextRunsOffMainAndReturns() async {
        let onMain = await withContext(Dispatchers.Default) { isOnMainThread() }
        XCTAssertFalse(onMain)
        let back = await withContext(Dispatchers.Main) { isOnMainThread() }
        XCTAssertTrue(back)
        let io = try? await withContext(Dispatchers.IO) { () throws -> Int in 42 }
        XCTAssertEqual(io, 42)
    }

    func testCancellingTheCallerCancelsTheBlock() async {
        let started = expectation(description: "started")
        let job = Task {
            await withContext(Dispatchers.Default) {
                started.fulfill()
                while isActive { try? await Task.sleep(nanoseconds: 1_000_000) }
                return isActive
            }
        }
        await fulfillment(of: [started], timeout: 2)
        job.cancel()
        let stillActive = await job.value
        XCTAssertFalse(stillActive, "cancellation reached the block on the background pool")
    }

    func testDelayThrowsWhenCancelled() async {
        let job = Task { () -> Bool in
            do { try await delay(10_000); return false } catch { return error is CancellationError }
        }
        job.cancel()
        let threw = await job.value
        XCTAssertTrue(threw)
    }

    func testCollectLatestCancelsThePreviousRun() async {
        let (stream, cont) = AsyncStream<Int>.makeStream()
        final class Log: @unchecked Sendable { var started: [Int] = []; var finished: [Int] = [] }
        let log = Log()
        let collector = Task {
            await stream.collectLatest { v in
                log.started.append(v)
                do { try await delay(v == 3 ? 0 : 200) } catch { return }
                log.finished.append(v)
            }
        }
        cont.yield(1); try? await delay(20)
        cont.yield(2); try? await delay(20)
        cont.yield(3); cont.finish()
        await collector.value
        XCTAssertEqual(log.started, [1, 2, 3])
        XCTAssertEqual(log.finished, [3], "1 and 2 were cancelled by newer values")
    }

    func testCancellingTheCollectorCancelsTheRunningAction() async {
        let (stream, cont) = AsyncStream<Int>.makeStream()
        let started = expectation(description: "started"), cancelled = expectation(description: "action cancelled")
        let collector = Task {
            await stream.collectLatest { _ in
                started.fulfill()
                do { try await delay(1_500) } catch { cancelled.fulfill() }
            }
        }
        cont.yield(1)
        await fulfillment(of: [started], timeout: 2)
        collector.cancel()
        XCTExpectFailure("060-10: collectLatest runs the action in a task of its own, which cancelling the collector leaves running")
        await fulfillment(of: [cancelled], timeout: 0.5)
        await collector.value
        cont.finish()
    }

    func testLaunchedEffectRestartsOnKeyChangeLikeTaskId() async {
        let root = TNode("root")
        let recomposer = Recomposer()
        let c = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
        let id = mutableStateOf(1)
        var started: [Int] = [], cancelled: [Int] = []
        c.setContent {
            let current = id.value
            LaunchedEffect(current) { _ in
                started.append(current)
                do { try await delay(10_000) } catch { cancelled.append(current) }
            }
        }
        try? await delay(20)
        id.value = 2
        Snapshot.sendApplyNotifications()
        recomposer.performRecompose()
        try? await delay(20)
        XCTAssertEqual(started, [1, 2])
        XCTAssertEqual(cancelled, [1], "the old effect was cancelled when the key changed")
        c.dispose()
        try? await delay(20)
        XCTAssertEqual(cancelled, [1, 2], "leaving the composition cancels the effect")
    }

    func testLaunchDuringCompositionWarns() {
        ComposeDiagnostics.reset()
        var warnings: [String] = []
        let saved = ComposeDiagnostics.handler
        let wasEnabled = ComposeDiagnostics.isEnabled
        ComposeDiagnostics.isEnabled = true
        ComposeDiagnostics.handler = { warnings.append($0) }
        defer { ComposeDiagnostics.handler = saved; ComposeDiagnostics.isEnabled = wasEnabled }

        let root = TNode("root")
        let c = Composition(rootNode: root, applier: TApplier(root), recomposer: Recomposer())
        c.setContent {
            let scope = rememberCoroutineScope()
            scope.launch { }          // wrong: in composition
        }
        XCTAssertEqual(warnings.count, 1)
        XCTAssertTrue(warnings[0].contains("CoroutineCreationDuringComposition"))
        c.dispose()
    }
}
