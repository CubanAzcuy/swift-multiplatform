// The parts of the WASI Dispatch stand-in that need nothing of WASI: times, and the order of the main queue's blocks.
// SwiftMultiplatformFoundationTests compiles this file (a link) on every platform; only WebAssembly ships it.
#if os(WASI) || WASI_DISPATCH_TESTS
public struct DispatchTimeInterval: Sendable, Equatable {
    public let nanos: Int64
    public static func seconds(_ n: Int) -> DispatchTimeInterval { .init(n, times: 1_000_000_000) }
    public static func milliseconds(_ n: Int) -> DispatchTimeInterval { .init(n, times: 1_000_000) }
    public static func microseconds(_ n: Int) -> DispatchTimeInterval { .init(n, times: 1_000) }
    public static func nanoseconds(_ n: Int) -> DispatchTimeInterval { .init(n, times: 1) }
    /// What is out of range stops at the end of it, as in Dispatch.
    private init(_ n: Int, times unit: Int64) {
        let (v, overflow) = Int64(n).multipliedReportingOverflow(by: unit)
        nanos = overflow ? (n < 0 ? .min : .max) : v
    }
}

/// Nanoseconds since the first use of the clock (not since the computer started). As in Dispatch, `UInt64.max` is the far
/// future and stays there, and arithmetic never goes back to 0, which Dispatch keeps for "now".
public struct DispatchTime: Sendable, Comparable {
    private static let start = ContinuousClock.now
    public let uptimeNanoseconds: UInt64
    public init(uptimeNanoseconds: UInt64) { self.uptimeNanoseconds = uptimeNanoseconds }
    public static let distantFuture = DispatchTime(uptimeNanoseconds: .max)
    public static func now() -> DispatchTime {
        let from = start                 // first: made on first use, and it must not be later than the time taken below
        let c = (ContinuousClock.now - from).components
        return DispatchTime(uptimeNanoseconds: UInt64(c.seconds) * 1_000_000_000 + UInt64(c.attoseconds / 1_000_000_000) + 1)
    }
    public static func < (a: DispatchTime, b: DispatchTime) -> Bool { a.uptimeNanoseconds < b.uptimeNanoseconds }
    public static func + (t: DispatchTime, i: DispatchTimeInterval) -> DispatchTime { t.advanced(i.nanos) }
    /// Infinity and NaN don't stop the app: minus infinity is the earliest time, the others the far future.
    public static func + (t: DispatchTime, seconds: Double) -> DispatchTime {
        let nanos = seconds * 1e9
        if nanos.isNaN { return .distantFuture }
        if nanos >= 9.2e18 { return .distantFuture }
        return t.advanced(nanos <= -9.2e18 ? .min : Int64(nanos))
    }
    private func advanced(_ nanos: Int64) -> DispatchTime {
        if self == .distantFuture { return self }
        if nanos >= 0 {
            let (v, overflow) = uptimeNanoseconds.addingReportingOverflow(UInt64(nanos))
            return overflow ? .distantFuture : DispatchTime(uptimeNanoseconds: v)
        }
        let back = nanos.magnitude
        return DispatchTime(uptimeNanoseconds: uptimeNanoseconds > back ? uptimeNanoseconds - back : 1)
    }
}

/// The main queue's order, whatever order the tasks that run it are given by the executor (JavaScriptKit's goes by
/// priority, and a task made with `Task { }` has its maker's): blocks run first in, first out, and `asyncAfter` blocks
/// join the line by deadline, equal deadlines in call order.
///
/// Every block gets a task of its own, which runs all that is still in line up to that block. So a task that never runs
/// (made before JavaScriptKit's executor was installed) holds nothing up: a later one runs its block first.
///
/// Blocks that keep posting blocks, or code that awaits one block after another, would never let the page draw, since a
/// JavaScript executor runs its jobs in one turn. A turn starts with the first block and lasts until a timer set then has
/// fired, which only the page's own loop can make it do: an empty line does not end it. After `turnBudget` in one turn the
/// next task sleeps first, which ends it.
///
/// One thread only: nothing here is locked.
final class WasiMainQueue {
    typealias Work = () -> Void
    /// How long the queue may go on in one turn: half a frame.
    static let turnBudget: UInt64 = 8_000_000
    /// The sleep that ends a turn, or sees that one has ended. A whole millisecond, so that it is a real timer in a browser.
    static let turnBreak: UInt64 = 1_000_000
    /// Before the first task has run, this many asks each get a task of their own.
    static let asksAlwaysGranted = 16
    /// JavaScript's timers count milliseconds in 32 bits; a longer wait would end at once.
    static let longestSleep: UInt64 = 2_147_483_647 * 1_000_000

    private let now: () -> UInt64
    /// Makes a task that sleeps so many nanoseconds (0: not at all) and then runs the job.
    private let spawn: (UInt64, @escaping Work) -> Void
    private var line: [(number: UInt64, work: Work)] = []
    private var first = 0                                       // where the line starts in the array
    private var lastNumber: UInt64 = 0
    private var timers = TimerHeap()
    /// The times the sleeping tasks of the timers wake at, the earliest last. Only a timer due before all of them needs one.
    private var wakes: [UInt64] = []
    private var turnStart: UInt64?
    private var turn: UInt64 = 0
    /// Whether one of this queue's tasks has run, which says that there is an executor to run them.
    private var hasRun = false
    /// Whether the line waits for the page to have had its turn.
    private var resting = false
    /// Until a task has run, one made may have been made without an executor, so more are asked for than are needed: how
    /// often, and when last. See `mayAskAgain`.
    private var asks = 0, askedAt: UInt64 = 0

    init(now: @escaping () -> UInt64, spawn: @escaping (UInt64, @escaping Work) -> Void) {
        self.now = now
        self.spawn = spawn
    }

    func async(_ work: @escaping Work) {
        lineUpDueTimers(now())                                  // what was due before this call runs before it
        post(through: lineUp(work))
    }

    /// For what was posted before there was an executor, when nothing more may be posted: a new task runs the line. Does
    /// nothing once a task has run.
    func runIfNoneHasRun() {
        if !hasRun, first < line.count, mayAskAgain() { post(through: lastNumber) }
    }

    func asyncAfter(deadline: UInt64, _ work: @escaping Work) {
        let time = now()
        if deadline <= time { return self.async(work) }
        if deadline == .max { return }                          // the far future never comes
        timers.insert(deadline, work)
        wakes.removeAll { $0 <= time }                          // overdue: late, or lost for want of an executor
        if !hasRun, mayAskAgain() { wakes.removeAll() }         // the sleeper of an earlier timer may be a lost one
        sleepForTheFirstTimer(time)
    }

    private func post(through number: UInt64) {
        spawn(0) { [self] in
            ran()
            run(through: number)
        }
    }

    /// For the first few times always, then once a millisecond: a loop that writes state or posts timers before the first
    /// task has run does not make a task each time, and what is asked for after the executor is installed gets one.
    private func mayAskAgain() -> Bool {
        let time = now()
        guard asks < Self.asksAlwaysGranted || time &- askedAt >= Self.turnBreak else { return false }
        asks += 1
        askedAt = time
        return true
    }

    private func ran() {
        guard !hasRun else { return }
        hasRun = true
        // What slept before this may have been lost with the tasks made without an executor.
        wakes.removeAll()
        sleepForTheFirstTimer(now())
    }

    private func sleepForTheFirstTimer(_ time: UInt64) {
        guard let deadline = timers.first else { return }
        // A task that wakes within a millisecond after the deadline serves it.
        if let earliest = wakes.last, earliest <= deadline &+ 999_999 { return }
        // Up to the next whole millisecond: a JavaScript timer drops the rest and would wake early.
        let wait = deadline > time ? min((min(deadline - time, Self.longestSleep) + 999_999) / 1_000_000 * 1_000_000, Self.longestSleep) : 0
        let wake = time &+ wait
        wakes.append(wake)
        spawn(wait) { [self] in
            if let i = wakes.lastIndex(of: wake) { wakes.remove(at: i) }    // before others are added: one may wake at the same time
            ran()
            turnStart = nil                                     // after a sleep the page has had its turn
            lineUpDueTimers(now())
            run(through: lastNumber)
            sleepForTheFirstTimer(now())                        // the next one, or this one again if it woke early
        }
    }

    private func lineUp(_ work: @escaping Work) -> UInt64 {
        lastNumber += 1
        line.append((lastNumber, work))
        return lastNumber
    }

    private func lineUpDueTimers(_ time: UInt64) {
        while let deadline = timers.first, deadline <= time { _ = lineUp(timers.removeFirst()) }
    }

    private func startTurn() {
        guard turnStart == nil else { return }
        turnStart = now()
        turn &+= 1
        let this = turn
        // A timer: it fires only when the page's loop comes round, so it tells an empty line from the end of the turn.
        spawn(Self.turnBreak) { [self] in if turn == this { turnStart = nil } }
    }

    /// One sleeping task for however many wait.
    private func rest() {
        guard !resting else { return }
        resting = true
        spawn(Self.turnBreak) { [self] in
            resting = false
            turnStart = nil
            run(through: lastNumber)
        }
    }

    private func run(through last: UInt64) {
        while first < line.count, line[first].number <= last {
            // Half a frame has gone by without the page having had a turn: the rest of the line waits for it.
            if let start = turnStart, now() &- start >= Self.turnBudget { return rest() }
            startTurn()
            let work = line[first].work
            line[first].work = {}                               // lets go of what the block holds
            first += 1
            work()
        }
        if first == line.count {
            line.removeAll(keepingCapacity: true)
            first = 0
        } else if first > 64, first > line.count / 2 {
            line.removeFirst(first)
            first = 0
        }
    }
}

/// The `asyncAfter` blocks: the earliest deadline first, equal deadlines in call order. Adding and taking are O(log n).
private struct TimerHeap {
    private struct Timer { let deadline: UInt64, number: UInt64; let work: WasiMainQueue.Work }
    private var heap: [Timer] = []
    private var lastNumber: UInt64 = 0

    /// The earliest deadline.
    var first: UInt64? { heap.first?.deadline }

    private func before(_ a: Int, _ b: Int) -> Bool {
        (heap[a].deadline, heap[a].number) < (heap[b].deadline, heap[b].number)
    }

    mutating func insert(_ deadline: UInt64, _ work: @escaping WasiMainQueue.Work) {
        lastNumber += 1
        heap.append(Timer(deadline: deadline, number: lastNumber, work: work))
        var i = heap.count - 1
        while i > 0, before(i, (i - 1) / 2) {
            heap.swapAt(i, (i - 1) / 2)
            i = (i - 1) / 2
        }
    }

    mutating func removeFirst() -> WasiMainQueue.Work {
        heap.swapAt(0, heap.count - 1)
        let timer = heap.removeLast()
        var i = 0
        while true {
            var child = 2 * i + 1
            if child >= heap.count { break }
            if child + 1 < heap.count, before(child + 1, child) { child += 1 }
            if !before(child, i) { break }
            heap.swapAt(i, child)
            i = child
        }
        return timer.work
    }
}
#endif
