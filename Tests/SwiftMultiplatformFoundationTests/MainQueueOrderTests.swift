import XCTest
// The same scenarios on the platform's own main queue and, on WebAssembly, on the stand-in: what one does, the other must.
#if os(WASI)
import SwiftMultiplatformFoundation
private typealias Queue = SwiftMultiplatformFoundation.DispatchQueue
private typealias Time = SwiftMultiplatformFoundation.DispatchTime
#else
import Dispatch
private typealias Queue = Dispatch.DispatchQueue
private typealias Time = Dispatch.DispatchTime
#endif

private final class Log: @unchecked Sendable { var ran: [Int] = []; var done: CheckedContinuation<Void, Never>? }

final class MainQueueOrderTests: XCTestCase {
    @MainActor
    func testBlocksOfTasksOfAllPrioritiesRunAsPosted() async {
        let log = Log()
        let priorities: [TaskPriority] = [.background, .utility, .medium, .userInitiated, .high, .low]
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            // Posted from one task each, in turn, so the order of posting is known.
            Task { @MainActor in
                for (i, p) in priorities.enumerated() {
                    await Task(priority: p) { @MainActor in Queue.main.async { log.ran.append(i) } }.value
                }
                Queue.main.async { c.resume() }
            }
        }
        XCTAssertEqual(log.ran, Array(priorities.indices))
    }

    @MainActor
    func testABlockPostedByABlockRunsAfterThoseInLine() async {
        let log = Log()
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            Queue.main.async {
                log.ran.append(1)
                Queue.main.async { log.ran.append(3); c.resume() }
            }
            Queue.main.async { log.ran.append(2) }
        }
        XCTAssertEqual(log.ran, [1, 2, 3])
    }

    @MainActor
    func testAsyncAfterRunsByDeadlineAndEqualDeadlinesInCallOrder() async {
        let log = Log()
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            let now = Time.now()
            let late = now + .milliseconds(200), soon = now + .milliseconds(20)
            Queue.main.asyncAfter(deadline: late) { log.ran.append(3); c.resume() }
            Queue.main.asyncAfter(deadline: soon) { log.ran.append(1) }
            Queue.main.asyncAfter(deadline: soon) { log.ran.append(2) }
        }
        XCTAssertEqual(log.ran, [1, 2, 3])
    }
}
