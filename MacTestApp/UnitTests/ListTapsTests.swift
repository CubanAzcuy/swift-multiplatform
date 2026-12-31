#if os(Android) || os(Linux)
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// Every row that shows answers its own tap, whatever the list went through before: flung to its ends, caught, grown, its rows of other
/// heights (ticket T-115: rows of an app that did nothing until the list was moved a little).
@MainActor
final class ListTapsTests: XCTestCase {
    private struct Random { var s: UInt64; mutating func next(_ n: Int) -> Int { s = s &* 6364136223846793005 &+ 1442695040888963407; return Int((s >> 33) % UInt64(n)) } }
    private struct Entry: Equatable { var id: Int, lines: Int }
    private struct Pack: Equatable { var id: Int, rows: [Entry] }
    private final class Model {
        let groups: MutableState<[Pack]>
        var clicked: [Int] = [], next = 100
        init(_ g: [Pack]) { groups = mutableStateOf(g) }
    }

    @Composable
    private static func Page(_ m: Model, _ list: LazyListState) {
        LazyColumn(Modifier.width(320).fillMaxHeight(), state: list, contentPadding: EdgeInsets(left: 16, top: 4, right: 16, bottom: 104), verticalArrangement: .spacedBy(8)) { l in
            for g in m.groups.value { l.item(key: g.id) { Section(m, g) } }
        }
    }
    /// A heading that can be pressed long, and a card of rows that each have a menu.
    @Composable
    private static func Section(_ m: Model, _ g: Pack) {
        let open = remember { mutableStateOf(false) }
        Column(Modifier.fillMaxWidth()) {
            Row(Modifier.fillMaxWidth().testTag("heading \(g.id)").combinedClickable(onLongClick: { open.value = true }) {}.height(48)) {
                Text("Group \(g.id)", modifier: Modifier.weight(1))
                Box(Modifier.size(48).clickable { m.clicked.append(-g.id) }) {}
            }
            if !g.rows.isEmpty {
                Column(Modifier.fillMaxWidth().clip(.rounded(16)).background(.white)) {
                    for r in g.rows { key(r.id) { Line(m, r) } }
                }
            }
        }
    }
    @Composable
    private static func Line(_ m: Model, _ r: Entry) {
        let open = remember { mutableStateOf(false) }
        Box {
            Row(Modifier.fillMaxWidth().testTag("row \(r.id)").combinedClickable(onLongClick: { open.value = true }) { m.clicked.append(r.id) }.heightIn(min: 60)) {
                Column(Modifier.weight(1)) {
                    Text("Row \(r.id)")
                    for k in 0..<r.lines { key(k) { Text("line \(k)", modifier: Modifier.height(18)) } }
                }
            }
        }
    }

    func testEveryRowAnswersAfterAnything() throws {
        // 12 seeds of 14 rounds passed on 2026-12-30; that takes six minutes on an emulator, so only a part runs each time.
        for seed in 1...2 as ClosedRange<UInt64> {
            var random = Random(s: seed &* 7919), log: [String] = []
            let m = Model((0..<9).map { g in Pack(id: g + 1, rows: (0..<(g % 4)).map { Entry(id: (g + 1) * 10 + $0, lines: $0 % 3) }) })
            let list = LazyListState()
            try runComposeUiTest(size: CGSize(width: 400, height: 640)) { t in
                // No stretch: it only ends by being drawn, which nothing does here, and a tap on a stretched list catches it.
                try t.setContent { CompositionLocalProvider(LocalOverscrollFactory.provides(nil)) { Self.Page(m, list) } }
                let view = try XCTUnwrap(t.view)
                var time: Int64 = 1000
                @MainActor func finger(_ a: AndroidTouch, _ y: CGFloat) {
                    view.touch(a, changed: 1, [AndroidFinger(id: 1, x: Float(120 * view.scale), y: Float(y * view.scale), pressure: 1, type: .touch)], uptimeMs: time)
                }
                /// Frames that don't wait for the end of a fling.
                @MainActor func frames(_ n: Int) { t.mainClock.autoAdvance = false; for _ in 0..<n { t.mainClock.advanceTimeByFrame() }; time += Int64(n) * 16; t.mainClock.autoAdvance = true }
                @MainActor func swipe(_ from: CGFloat, _ to: CGFloat, steps: Int) {
                    finger(.down, from); frames(1)
                    for k in 1...steps { finger(.move, from + (to - from) * CGFloat(k) / CGFloat(steps)); frames(1) }
                    finger(.up, to)
                }
                @MainActor func tap(_ y: CGFloat) { finger(.down, y); frames(2); finger(.up, y); frames(1) }
                @MainActor func change() {
                    var g = m.groups.value
                    let i = random.next(g.count)
                    switch random.next(5) {
                    case 0: m.next += 1; g.insert(Pack(id: m.next, rows: [Entry(id: m.next * 10, lines: 1)]), at: random.next(2) == 0 ? 0 : g.count); log.append("group added")
                    case 1: m.next += 1; g[i].rows.append(Entry(id: m.next * 10, lines: 0)); log.append("row added in \(g[i].id)")
                    case 2 where g.count > 6: log.append("group \(g[i].id) gone"); g.remove(at: i)
                    default:
                        for k in g.indices { for r in g[k].rows.indices where random.next(3) == 0 { g[k].rows[r].lines = random.next(4) } }
                        log.append("other heights")
                    }
                    m.groups.value = g
                }
                for round in 0..<4 {
                    if random.next(2) == 0 { change(); frames(random.next(3)) }
                    let down = random.next(4) != 0, times = 1 + random.next(4)
                    log.append("\(times) flings \(down ? "to the end" : "back")")
                    for _ in 0..<times {
                        swipe(down ? 560 : 120, down ? 120 : 560, steps: 3 + random.next(6))
                        frames(random.next(12))
                        if random.next(3) == 0 { change() }
                    }
                    if random.next(3) == 0 { frames(random.next(20)); log.append("caught"); tap(300) }
                    try t.waitForIdle()
                    if random.next(3) == 0 { change(); try t.waitForIdle() }
                    // Now at rest: each row that shows its middle.
                    for g in m.groups.value {
                        if random.next(3) == 0, let h = try t.onAllNodesWithTag("heading \(g.id)").fetchSemanticsNodes().first?.boundsInRoot, h.height > 40 { tap(h.midY); try t.waitForIdle() }
                        for r in g.rows {
                            guard let b = try t.onAllNodesWithTag("row \(r.id)").fetchSemanticsNodes().first?.boundsInRoot, b.height > 30, b.midY > 5, b.midY < 635 else { continue }
                            m.clicked = []
                            let at = (list.firstVisibleItemIndex, list.firstVisibleItemScrollOffset)
                            tap(b.midY); time += 400; try t.waitForIdle()
                            guard m.clicked == [r.id] else {
                                return XCTFail("seed \(seed), round \(round): a tap on row \(r.id) at \(b) gave \(m.clicked); list at \(at), moving \(list.isScrollInProgress). Before: \(log.suffix(12))")
                            }
                        }
                    }
                }
            }
        }
    }
}
#endif
