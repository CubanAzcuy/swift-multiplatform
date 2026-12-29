import XCTest

/// An executor that runs the queue's tasks when and in the order the test says.
private final class FakeExecutor {
    var time: UInt64 = 1_000
    var tasks: [(sleep: UInt64, wake: UInt64, job: () -> Void)] = []
    var ran: [String] = []
    lazy var queue = WasiMainQueue(now: { [unowned self] in time }) { [unowned self] sleep, job in tasks.append((sleep, time + sleep, job)) }

    func block(_ name: String) -> () -> Void { { [unowned self] in ran.append(name) } }
    /// Runs the task made `i`th of those waiting.
    func run(_ i: Int = 0) { tasks.remove(at: i).job() }
    /// As a browser does: the tasks that don't sleep first, then the sleeper that wakes first, at its time.
    func step() {
        if let i = tasks.firstIndex(where: { $0.sleep == 0 }) { return run(i) }
        let i = tasks.indices.min { tasks[$0].wake < tasks[$1].wake }!
        time = max(time, tasks[i].wake)
        run(i)
    }
    func runAsABrowser() { while !tasks.isEmpty { step() } }
    /// A timer of the page's own, as `setTimeout(job, 0)`.
    func pageTimer(_ job: @escaping () -> Void) { tasks.append((1, time, job)) }
    /// All of them, the last made first: the worst a priority queue can do.
    func runBackwards() { while !tasks.isEmpty { run(tasks.count - 1) } }
}

private let ms: UInt64 = 1_000_000

final class WasiMainQueueTests: XCTestCase {
    func testBlocksRunInTheOrderPostedWhicheverTaskRunsFirst() {
        let e = FakeExecutor()
        for name in ["a", "b", "c"] { e.queue.async(e.block(name)) }
        e.run(1)                        // b's task: a is ahead of b
        XCTAssertEqual(e.ran, ["a", "b"])
        e.runBackwards()
        XCTAssertEqual(e.ran, ["a", "b", "c"])
    }

    func testATaskThatNeverRunsHoldsNothingUp() {
        let e = FakeExecutor()
        e.queue.async(e.block("before the executor"))
        e.tasks = []                    // lost, as a task made before JavaScriptKit's executor is installed
        e.queue.async(e.block("after"))
        e.runBackwards()
        XCTAssertEqual(e.ran, ["before the executor", "after"])
    }

    func testABlockPostedByABlockWaitsBehindThoseInLine() {
        let e = FakeExecutor()
        e.queue.async { e.ran.append("a"); e.queue.async(e.block("posted by a")) }
        e.queue.async(e.block("b"))
        e.run(1)
        XCTAssertEqual(e.ran, ["a", "b"], "the task runs no further than its own block")
        e.runBackwards()
        XCTAssertEqual(e.ran, ["a", "b", "posted by a"])
    }

    func testBlocksThatPostBlocksLetThePageHaveATurn() {
        let e = FakeExecutor()
        var blocks = 0, pageRanAfter = 0
        func again() { blocks += 1; e.time += 1 * ms; if blocks < 30 { e.queue.async(again) } }
        e.pageTimer { pageRanAfter = blocks }
        e.queue.async(again)
        e.runAsABrowser()
        XCTAssertEqual(blocks, 30)
        XCTAssertEqual(pageRanAfter, 8, "after 8 ms without a break")
    }

    /// The pause is decided as each block is about to run, not when it is posted.
    func testBlocksPostedAllAtOnceLetThePageHaveATurn() {
        let e = FakeExecutor()
        var blocks: [Int] = [], pageRanAfter = 0
        e.pageTimer { pageRanAfter = blocks.count }
        for i in 0..<100 { e.queue.async { blocks.append(i); e.time += 1 * ms } }
        e.runAsABrowser()
        XCTAssertEqual(pageRanAfter, 8)
        XCTAssertEqual(blocks, Array(0..<100))
    }

    /// `await` a block, then post the next one: the line is empty between them, the page has had no turn.
    func testAnEmptyLineDoesNotEndTheTurn() {
        let e = FakeExecutor()
        var blocks = 0, pageRanAfter = 0
        e.pageTimer { pageRanAfter = blocks }
        while blocks < 30 {
            let before = blocks
            e.queue.async { blocks += 1; e.time += 1 * ms }
            while blocks == before { e.step() }     // its `await` goes on in the same turn and posts the next
        }
        e.runAsABrowser()
        XCTAssertEqual(pageRanAfter, 8)
    }

    func testAfterThePageHasHadItsTurnThereIsNoPause() {
        let e = FakeExecutor()
        for _ in 0..<5 {
            e.queue.async { e.time += 20 * ms }
            XCTAssertEqual(e.tasks.map(\.sleep), [0])
            e.runAsABrowser()
        }
    }

    func testAsyncAfterRunsByDeadlineWhateverOrderTheSleepsEndIn() {
        let e = FakeExecutor()
        e.queue.asyncAfter(deadline: e.time + 300 * ms, e.block("300"))
        e.queue.asyncAfter(deadline: e.time + 5 * ms, e.block("5"))
        e.time += 400 * ms
        e.run(0)                        // WasmKit wakes sleeps in the order they were asked for
        XCTAssertEqual(e.ran, ["5", "300"])
        e.runBackwards()
        XCTAssertEqual(e.ran, ["5", "300"])
    }

    func testEqualDeadlinesRunInCallOrder() {
        let e = FakeExecutor()
        for name in ["a", "b", "c"] { e.queue.asyncAfter(deadline: e.time + 5 * ms, e.block(name)) }
        e.time += 5 * ms
        e.runBackwards()
        XCTAssertEqual(e.ran, ["a", "b", "c"])
    }

    func testADueTimerRunsBeforeWhatIsPostedLater() {
        let e = FakeExecutor()
        e.queue.async(e.block("first"))
        e.queue.asyncAfter(deadline: e.time + 5 * ms, e.block("timer"))
        e.time += 6 * ms
        e.queue.async(e.block("later"))
        e.runBackwards()
        XCTAssertEqual(e.ran, ["first", "timer", "later"])
    }

    func testADeadlineThatHasPassedIsAsync() {
        let e = FakeExecutor()
        e.queue.async(e.block("a"))
        e.queue.asyncAfter(deadline: e.time, e.block("b"))
        e.queue.async(e.block("c"))
        XCTAssertEqual(e.tasks.map(\.sleep), [0, 0, 0])
        e.runBackwards()
        XCTAssertEqual(e.ran, ["a", "b", "c"])
    }

    func testATimerThatWakesEarlySleepsAgain() {
        let e = FakeExecutor()
        e.queue.asyncAfter(deadline: e.time + 5 * ms + 1, e.block("a"))
        XCTAssertEqual(e.tasks.map(\.sleep), [6 * ms], "up to the whole millisecond")
        e.time += 5 * ms
        e.run()
        XCTAssertEqual(e.ran, [])
        XCTAssertEqual(e.tasks.map(\.sleep), [1 * ms])
        e.time += 1 * ms
        e.run()
        XCTAssertEqual(e.ran, ["a"])
        e.runAsABrowser()
        XCTAssertEqual(e.ran, ["a"])
    }

    func testTheFarFutureNeverComesAndALongWaitIsSleptInParts() {
        let e = FakeExecutor()
        e.queue.asyncAfter(deadline: .max, e.block("never"))
        XCTAssertTrue(e.tasks.isEmpty)
        e.queue.asyncAfter(deadline: .max - 1, e.block("in centuries"))
        XCTAssertEqual(e.tasks.map(\.sleep), [WasiMainQueue.longestSleep])
    }

    func testThousandsOfTimersNeedFewSleepers() {
        for latestFirst in [false, true] {
            let e = FakeExecutor()
            var ran: [Int] = []
            e.queue.async {}
            e.runAsABrowser()          // a running app: before the first block, sleepers are asked for more freely
            let order = latestFirst ? Array((0..<16_000).reversed()) : Array(0..<16_000)
            for i in order { e.queue.asyncAfter(deadline: e.time + 100 * ms + UInt64(i) * 10_000) { ran.append(i) } }
            XCTAssertLessThanOrEqual(e.tasks.count, 161, "at most one a millisecond")
            e.runAsABrowser()
            XCTAssertEqual(ran, Array(0..<16_000))
        }
    }

    func testTimersInAnyOrderRunByDeadlineThenByCall() {
        let e = FakeExecutor()
        var ran: [Int] = []
        let delays = (0..<300).map { UInt64(($0 * 7919) % 41) }       // many equal ones
        for (i, d) in delays.enumerated() { e.queue.asyncAfter(deadline: e.time + d * ms + 1) { ran.append(i) } }
        e.runAsABrowser()
        XCTAssertEqual(ran, delays.indices.sorted { (delays[$0], $0) < (delays[$1], $1) })
    }

    /// Its sleeper is lost with the other tasks made before the executor: the first task that runs makes another.
    func testATimerPostedBeforeTheExecutorStillFires() {
        let e = FakeExecutor()
        e.queue.asyncAfter(deadline: e.time + 10 * ms, e.block("early"))
        e.tasks = []
        e.queue.asyncAfter(deadline: e.time + 20 * ms, e.block("later"))
        e.queue.async(e.block("now"))
        e.runAsABrowser()
        XCTAssertEqual(e.ran, ["now", "early", "later"])
    }

    /// Nothing but timers: the one posted after the executor was installed brings the lost one with it.
    func testALaterTimerRecoversOnePostedBeforeTheExecutor() {
        let e = FakeExecutor()
        e.queue.asyncAfter(deadline: e.time + 10 * ms, e.block("early"))
        e.tasks = []
        e.queue.asyncAfter(deadline: e.time + 20 * ms, e.block("later"))
        e.runAsABrowser()
        XCTAssertEqual(e.ran, ["early", "later"])
    }

    /// Each state write before the first block asks for the line to be run.
    func testAskingAgainAndAgainBeforeTheFirstBlockMakesFewTasks() {
        let e = FakeExecutor()
        e.queue.async(e.block("apply"))
        for _ in 0..<20_000 { e.queue.runIfNoneHasRun() }
        XCTAssertLessThanOrEqual(e.tasks.count, 1 + WasiMainQueue.asksAlwaysGranted)
        e.tasks = []                    // all made before the executor
        e.time += 1 * ms
        e.queue.runIfNoneHasRun()
        e.runAsABrowser()
        XCTAssertEqual(e.ran, ["apply"])
    }

    /// The runtime posts its apply once and waits for it: what was lost has to be run without another block.
    func testWhatWasPostedBeforeTheExecutorCanBeRunAgain() {
        let e = FakeExecutor()
        e.queue.async(e.block("early"))
        e.tasks = []
        e.queue.runIfNoneHasRun()
        e.runAsABrowser()
        XCTAssertEqual(e.ran, ["early"])
        e.queue.runIfNoneHasRun()
        XCTAssertTrue(e.tasks.isEmpty, "nothing once a task has run")
    }

    func testALongLineKeepsItsOrder() {
        let e = FakeExecutor()
        for i in 0..<500 { e.queue.async { e.ran.append("\(i)") } }
        while !e.tasks.isEmpty { e.run(); if e.ran.count == 200 { e.queue.async(e.block("500")) } }
        XCTAssertEqual(e.ran, (0...500).map(String.init))
    }
}

/// The stand-in's times answer as Dispatch's do at the ends of the range (tried against libdispatch on macOS).
final class WasiDispatchTimeTests: XCTestCase {
    private let base = DispatchTime(uptimeNanoseconds: 1_000_000_000_000)

    func testInfinityAndNaNDoNotTrap() {
        XCTAssertEqual(base + Double.infinity, .distantFuture)
        XCTAssertEqual(base + Double.nan, .distantFuture)
        XCTAssertEqual(base + -Double.nan, .distantFuture)
        XCTAssertEqual((base + -Double.infinity).uptimeNanoseconds, 1)
    }

    func testWhatIsOutOfRangeStopsAtTheEnd() {
        XCTAssertEqual(base + 1e30, .distantFuture)
        XCTAssertEqual((base + -1e30).uptimeNanoseconds, 1)
        XCTAssertEqual((base + -999).uptimeNanoseconds, 1_000_000_000)
        XCTAssertEqual((base + -5000.0).uptimeNanoseconds, 1)
        XCTAssertEqual((base + DispatchTimeInterval.seconds(-5000)).uptimeNanoseconds, 1)
        XCTAssertGreaterThan(base + DispatchTimeInterval.seconds(Int.max), base)        // saturates, no trap
    }

    func testTheFarFutureStaysThere() {
        XCTAssertEqual(DispatchTime.distantFuture + DispatchTimeInterval.seconds(1), .distantFuture)
        XCTAssertEqual(DispatchTime.distantFuture + -1.0, .distantFuture)
    }

    func testOrdinaryTimes() {
        XCTAssertEqual((base + 1.5).uptimeNanoseconds, 1_001_500_000_000)
        XCTAssertEqual((base + DispatchTimeInterval.milliseconds(16)).uptimeNanoseconds, 1_000_016_000_000)
        XCTAssertLessThan(DispatchTime.now(), DispatchTime.now() + 1.0)
    }
}
