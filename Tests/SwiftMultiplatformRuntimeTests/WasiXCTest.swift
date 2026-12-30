// SPDX-License-Identifier: Apache-2.0
// What the tests use that WebAssembly's XCTest and Foundation don't have. See Tools/test-wasm.sh.
#if os(WASI)
import SwiftMultiplatformFoundation
import Foundation
import XCTest

// XCTest brings Foundation in; the library's own types are the ones meant.
typealias NSObject = SwiftMultiplatformFoundation.NSObject
typealias Data = SwiftMultiplatformFoundation.Data
typealias NSLock = SwiftMultiplatformFoundation.NSLock
typealias NSRecursiveLock = SwiftMultiplatformFoundation.NSRecursiveLock
typealias Thread = SwiftMultiplatformFoundation.Thread
typealias CGFloat = SwiftMultiplatformFoundation.CGFloat
typealias Date = Foundation.Date

/// One thread: the iterations run one after another. What a test says about threads is not checked here.
extension DispatchQueue {
    static func concurrentPerform(iterations: Int, execute work: (Int) -> Void) {
        for i in 0..<iterations { work(i) }
    }
}

/// Runs the jobs that wait, those of the main actor too, from inside a test that doesn't suspend, as turning a run loop
/// does. It is the cooperative executor's own way of running them (swift/Runtime/Concurrency.h).
@_silgen_name("swift_task_donateThreadToGlobalExecutorUntil")
private func runJobs(_ done: @convention(c) (UnsafeMutableRawPointer?) -> Bool, _ context: UnsafeMutableRawPointer?)

struct RunLoop {
    static let main = RunLoop()
    nonisolated(unsafe) fileprivate static var turns = 0, reached = 0, ended = 0
    func run(until end: Date) {
        // A job that keeps yielding ends the turn: when the time is up, and the blocks posted before this have run, as a
        // run loop runs them. A test that never turns it leaves them all for the next one that does.
        RunLoop.turns += 1
        let turn = RunLoop.turns
        DispatchQueue.main.async { RunLoop.reached = turn }
        let limit = max(end, Date(timeIntervalSinceNow: 60))
        Task.detached {
            while Date() < end || (RunLoop.reached < turn && Date() < limit) { await Task.yield() }
            // And what is ready then, however long a pending sleep made the last yield take.
            for _ in 0..<50 { await Task.yield() }
            RunLoop.ended = turn
        }
        runJobs({ context in RunLoop.ended >= Int(bitPattern: context) }, UnsafeMutableRawPointer(bitPattern: turn))
    }
}

final class XCTestExpectation: @unchecked Sendable {
    let description: String
    var expectedFulfillmentCount = 1
    fileprivate var count = 0
    init(description: String) { self.description = description }
    func fulfill() { count += 1 }
}

extension XCTestCase {
    func expectation(description: String) -> XCTestExpectation { XCTestExpectation(description: description) }

    /// Suspends until they are fulfilled, which lets the other tasks run.
    /// Under WasmKit, Swift's executor sits out a pending `Task.sleep` before it runs what is ready: a test that waits
    /// while a long sleep is pending waits for all of it, so such tests are compiled out where they are.
    func fulfillment(of expectations: [XCTestExpectation], timeout: Double, file: StaticString = #filePath, line: UInt = #line) async {
        let end = Date(timeIntervalSinceNow: timeout)
        while expectations.contains(where: { $0.count < $0.expectedFulfillmentCount }), Date() < end { await Task.yield() }
        for e in expectations where e.count < e.expectedFulfillmentCount {
            XCTFail("not fulfilled: \(e.description)", file: file, line: line)
        }
    }

    func wait(for expectations: [XCTestExpectation], timeout: Double, file: StaticString = #filePath, line: UInt = #line) {
        let end = Date(timeIntervalSinceNow: timeout)
        while expectations.contains(where: { $0.count < $0.expectedFulfillmentCount }), Date() < end {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.001))
        }
        for e in expectations where e.count < e.expectedFulfillmentCount {
            XCTFail("not fulfilled: \(e.description)", file: file, line: line)
        }
    }
}
#endif
