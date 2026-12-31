#if DEBUG
import XCTest
import UIKit
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// The scroll bar against UIKit's own, and against rows whose sizes are known.
@MainActor
final class ScrollIndicatorTests: XCTestCase, UITableViewDataSource, UITableViewDelegate {
    private var window: UIWindow!
    private static let size = CGSize(width: 360, height: 560)
    override func setUp() {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first!
        window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: CGPoint(x: 100, y: 200), size: Self.size)
        window.rootViewController = UIViewController()
        window.isHidden = false
    }
    override func tearDown() { window.isHidden = true; window = nil }
    private func pump(_ s: Double = 0.05) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }

    /// Rows of very different heights.
    private static func height(_ i: Int) -> CGFloat { [44, 180, 60, 300, 90, 44, 44, 520][i * 7 % 8] }
    private static func top(_ i: Int) -> CGFloat { (0..<i).reduce(0) { $0 + height($1) } }

    // MARK: UIKit
    func tableView(_ t: UITableView, numberOfRowsInSection s: Int) -> Int { 100 }
    func tableView(_ t: UITableView, cellForRowAt i: IndexPath) -> UITableViewCell { UITableViewCell() }
    func tableView(_ t: UITableView, heightForRowAt i: IndexPath) -> CGFloat { Self.height(i.row) }
    func tableView(_ t: UITableView, estimatedHeightForRowAt i: IndexPath) -> CGFloat { 100 }

    private func nativeBar(_ v: UIScrollView, vertical: Bool = true) -> CGRect? {
        v.subviews.filter { "\(type(of: $0))".contains("ScrollIndicator") }.map { $0.convert($0.bounds, to: v.superview) }
            .first { vertical ? $0.width < $0.height : $0.width > $0.height }
    }
    func testNativeBars() {
        let host = window.rootViewController!.view!
        var found = 0
        func show(_ name: String, content: CGSize, insets: UIEdgeInsets = .zero, at offsets: [CGFloat]) {
            let v = UIScrollView(frame: CGRect(origin: .zero, size: Self.size))
            v.contentInsetAdjustmentBehavior = .never
            v.contentSize = content; v.contentInset = insets; v.verticalScrollIndicatorInsets = insets
            host.addSubview(v)
            for y in offsets {
                v.flashScrollIndicators(); v.contentOffset.y = y; v.layoutIfNeeded(); pump()
                if let bar = nativeBar(v), bar.width > 0, bar.height > 0 { found += 1 }
                print("NATIVE_BAR \(name) offset \(y) bar \(nativeBar(v).map { "\($0)" } ?? "none")")
            }
            v.removeFromSuperview()
        }
        show("2000", content: CGSize(width: 360, height: 2000), at: [0, 360, 720, 1440, -20, -60, -200, 1460, 1500, 1640])
        show("40000", content: CGSize(width: 360, height: 40000), at: [0, 20000, 39440, -20, -60, 39500])
        show("700", content: CGSize(width: 360, height: 700), at: [0, 70, 140])
        show("inset 100/50", content: CGSize(width: 360, height: 2000), insets: UIEdgeInsets(top: 100, left: 0, bottom: 50, right: 0), at: [-100, 0, 700, 1490, -160, 1550])
        show("both axes", content: CGSize(width: 900, height: 2000), at: [0, 1440])
        XCTAssertGreaterThan(found, 0, "UIKit shows no indicator to measure")
        let t = UITableView(frame: CGRect(origin: .zero, size: Self.size))
        t.contentInsetAdjustmentBehavior = .never
        t.dataSource = self; t.delegate = self; t.separatorStyle = .none
        host.addSubview(t); pump()
        let end = Self.top(100) - 560
        for y in stride(from: CGFloat(0), through: end, by: 500) {
            t.flashScrollIndicators(); t.contentOffset.y = y; t.layoutIfNeeded(); pump(0.01)
            print("NATIVE_TABLE offset \(t.contentOffset.y) content \(t.contentSize.height) of \(Self.top(100)) bar \(nativeBar(t).map { "\($0.minY) \($0.height)" } ?? "none")")
        }
        // Behind a large title.
        let page = UITableViewController(style: .plain)
        page.tableView.dataSource = self; page.tableView.delegate = self
        page.title = "Movies"
        let nav = UINavigationController(rootViewController: page)
        nav.navigationBar.prefersLargeTitles = true
        window.rootViewController = nav
        pump(0.3)
        let rest = page.tableView.contentOffset.y
        for y in [0, 10, 26, 52, 60, 200, -30, -80] as [CGFloat] {
            page.tableView.flashScrollIndicators(); page.tableView.contentOffset.y = rest + y; page.tableView.layoutIfNeeded(); pump()
            print("NATIVE_TITLE rest \(rest) moved \(y) bar \(nativeBar(page.tableView).map { "\($0)" } ?? "none") navbar \(nav.navigationBar.frame) insets \(page.tableView.adjustedContentInset)")
        }
    }

    /// Which ends UIKit keeps free, by where the scroll view lies in its window.
    func testNativeEnds() {
        let scene = window.windowScene!, screen = scene.screen.bounds
        func measure(_ name: String, in w: UIWindow, _ frame: CGRect, adjusts: Bool = false) {
            let v = UIScrollView(frame: frame)
            v.contentInsetAdjustmentBehavior = .never; v.automaticallyAdjustsScrollIndicatorInsets = adjusts
            v.contentSize = CGSize(width: frame.width, height: 3 * frame.height)
            w.rootViewController!.view.addSubview(v)
            defer { v.removeFromSuperview() }
            func end(_ y: CGFloat) -> CGRect { v.flashScrollIndicators(); v.contentOffset.y = y; v.layoutIfNeeded(); pump(); v.flashScrollIndicators(); v.layoutIfNeeded(); return nativeBar(v) ?? .null }
            _ = end(50)
            let top = end(1), bottom = end(2 * frame.height - 1)
            print("NATIVE_END \(name) adjusts \(adjusts) free above \(top.minY - frame.minY) below \(frame.maxY - bottom.maxY) right \(frame.maxX - top.maxX) window \(w.frame) safe \(w.safeAreaInsets) view \(v.safeAreaInsets) insets \(v.verticalScrollIndicatorInsets)")
        }
        let whole = CGRect(origin: .zero, size: Self.size)
        for adjusts in [false, true] {
            measure("small window, all", in: window, whole, adjusts: adjusts)
            measure("small window, 1 in", in: window, whole.insetBy(dx: 1, dy: 1), adjusts: adjusts)
            measure("small window, 40 in", in: window, whole.insetBy(dx: 40, dy: 40), adjusts: adjusts)
        }
        window.rootViewController!.view.layer.cornerRadius = 20; window.rootViewController!.view.clipsToBounds = true
        measure("small window, view with corners 20", in: window, whole)
        let full = UIWindow(windowScene: scene); full.rootViewController = UIViewController(); full.isHidden = false
        defer { full.isHidden = true }
        print("NATIVE_END screen \(screen) scene \(scene.coordinateSpace.bounds)")
        let page = CGRect(origin: .zero, size: full.bounds.size)
        for adjusts in [false, true] {
            measure("full, all", in: full, page, adjusts: adjusts)
            measure("full, from 100 down", in: full, page.inset(by: UIEdgeInsets(top: 100, left: 0, bottom: 0, right: 0)), adjusts: adjusts)
            measure("full, 30 off the bottom", in: full, page.inset(by: UIEdgeInsets(top: 0, left: 0, bottom: 30, right: 0)), adjusts: adjusts)
            measure("full, 20 off the right", in: full, page.inset(by: UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 20)), adjusts: adjusts)
            measure("full, 80 off the right", in: full, page.inset(by: UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 80)), adjusts: adjusts)
            measure("full, middle", in: full, page.insetBy(dx: 0, dy: 200), adjusts: adjusts)
        }
    }

    // MARK: Ours
    private func bar(_ view: ComposeView) throws -> ScrollIndicatorNode {
        pump(0.03); _ = view.captureImage()
        var bars: [ScrollIndicatorNode] = []
        view.rootNode.allNodes(ScrollIndicatorNode.self, into: &bars)
        return try XCTUnwrap(bars.first)
    }
    private func shown(_ content: @escaping () -> Void) throws -> ComposeView {
        let view = try XCTUnwrap(ComposeView(frame: CGRect(origin: .zero, size: Self.size)) { CompositionLocalProvider(LocalControlLook.provides(.iOS), content: content) })
        window.rootViewController!.view.addSubview(view)
        pump(0.2); _ = view.captureImage()
        return view
    }

    func testRowsOfDifferentHeights() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("the Mac's scroll bars are AppKit's")
        #endif
        let list = LazyListState()
        let view = try shown { LazyColumn(Modifier.empty.fillMaxSize(), state: list) { $0.items(count: 100) { i in Box(Modifier.empty.fillMaxWidth().height(Self.height(i))) {} } } }
        list.setScrollInProgress(true)
        var truth: CGFloat = 0, last: CGFloat = -1, back: CGFloat = 0
        let end = Self.top(100) - 560
        while truth < end {
            truth = min(end, truth + 100)
            _ = list.scrollBy(100)
            let b = try bar(view), e = try XCTUnwrap(list.extent?())
            XCTAssertEqual(e.position, truth, accuracy: 0.5, "the real place, whatever rows are on screen")
            back = max(back, last - b.thumb.minY); last = b.thumb.minY
        }
        let b = try bar(view), e = try XCTUnwrap(list.extent?())
        print("OUR_LIST went back \(back) end \(b.thumb)")
        XCTAssertEqual(e.content, Self.top(100), accuracy: 0.5)
        // UIKit with a delegate's estimate of 100 slips back by as much where a tall row turns up.
        let t = UITableView(frame: CGRect(origin: .zero, size: Self.size))
        t.contentInsetAdjustmentBehavior = .never; t.automaticallyAdjustsScrollIndicatorInsets = false
        t.dataSource = self; t.delegate = self; t.separatorStyle = .none
        window.rootViewController!.view.addSubview(t); pump()
        var native: CGFloat = 0, before: CGFloat = -1
        for y in stride(from: CGFloat(100), through: end, by: 100) {
            t.contentOffset.y = y; t.layoutIfNeeded(); pump(0.005)
            guard let n = nativeBar(t) else { continue }
            native = max(native, before - n.minY); before = n.minY
        }
        t.removeFromSuperview()
        print("SLIP ours \(back) UIKit \(native)")
        XCTAssertLessThan(back, max(1, native) + 1)
        // Up again all is known: exact, and steady.
        let length = b.thumb.height
        for _ in 0..<20 { truth -= 300; _ = list.scrollBy(-300); XCTAssertEqual(try bar(view).thumb.height, length, accuracy: 0.1) }
        XCTAssertEqual(try XCTUnwrap(list.extent?()).position, truth, accuracy: 0.5)
    }

    func testRubberBandKeepsTheBarAtItsEnd() throws {
        let scroll = ScrollState()
        let view = try shown { Column(Modifier.empty.fillMaxSize().verticalScroll(scroll)) { Box(Modifier.empty.fillMaxWidth().height(2000)) {} } }
        scroll.setScrollInProgress(true)
        _ = scroll.dispatchRawDelta(10); _ = try bar(view)
        _ = scroll.dispatchRawDelta(-10)
        let top = try bar(view).thumb
        _ = scroll.overscroll.applyToScroll(-80, source: .userInput) { scroll.dispatchRawDelta($0) }
        let pulled = try bar(view).thumb
        print("OUR_PULL rest \(top) pulled \(pulled) by \(scroll.overscroll.displacement)")
        XCTAssertGreaterThan(scroll.overscroll.displacement, 10)
        XCTAssertEqual(pulled.minY, top.minY, accuracy: 0.5, "pulled down at the top, the bar stays at the top")
        XCTAssertLessThan(pulled.height, top.height)
        _ = scroll.overscroll.applyToScroll(80, source: .userInput) { scroll.dispatchRawDelta($0) }
        _ = scroll.dispatchRawDelta(5000)
        let bottom = try bar(view).thumb
        _ = scroll.overscroll.applyToScroll(80, source: .userInput) { scroll.dispatchRawDelta($0) }
        XCTAssertEqual(try bar(view).thumb.maxY, bottom.maxY, accuracy: 0.5, "and at the bottom at the bottom")
    }

    /// The same places as UIScrollView's, to half a point.
    func testPlacesAreUIKits() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("the Mac's scroll bars are AppKit's")
        #endif
        let scroll = ScrollState()
        // Away from the corners, which `testEndsAreUIKitsInTheCorners` looks at.
        window.frame = CGRect(x: 0, y: 0, width: Self.size.width + 100, height: Self.size.height); window.layoutIfNeeded()
        let v = UIScrollView(frame: CGRect(origin: .zero, size: Self.size))
        v.contentInsetAdjustmentBehavior = .never; v.automaticallyAdjustsScrollIndicatorInsets = false
        v.contentSize = CGSize(width: 360, height: 2000)
        window.rootViewController!.view.addSubview(v)
        let view = try shown { Column(Modifier.empty.fillMaxSize().verticalScroll(scroll)) { Box(Modifier.empty.fillMaxWidth().height(2000)) {} } }
        scroll.setScrollInProgress(true)
        for y in [90, 360, 720, 1100, 1440] as [CGFloat] {
            _ = scroll.dispatchRawDelta(y - scroll.value)
            v.flashScrollIndicators(); v.contentOffset.y = y; v.layoutIfNeeded(); pump()
            let ours = try bar(view).thumb, theirs = try XCTUnwrap(nativeBar(v))
            print("SAME ours \(ours) UIKit \(theirs)")
            XCTAssertEqual(ours.minY, theirs.minY, accuracy: 0.6)
            XCTAssertEqual(ours.height, theirs.height, accuracy: 0.6)
            XCTAssertEqual(ours.minX, theirs.minX, accuracy: 0.6)
        }
    }

    /// Right to left a horizontal scroller starts at the right, and so does its bar.
    func testHorizontalBarRightToLeft() throws {
        let scroll = ScrollState()
        let view = try shown { CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) { Row(Modifier.empty.fillMaxSize().horizontalScroll(scroll)) { Box(Modifier.empty.width(2000).fillMaxHeight()) {} } } }
        scroll.setScrollInProgress(true)
        _ = scroll.dispatchRawDelta(10); pump()
        let first = try bar(view).thumb
        XCTAssertGreaterThan(first.midX, Self.size.width / 2)
        _ = scroll.dispatchRawDelta(800); pump()
        XCTAssertLessThan(try bar(view).thumb.midX, first.midX, "on towards the left")
    }

    /// Out of the screen's round corners, wherever the container lies: UIKit's ends, to half a point, both ways.
    func testEndsAreUIKitsInTheCorners() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("the Mac's scroll bars are AppKit's")
        #endif
        // A window of the whole screen, as an app has: for a smaller one UIKit tells no radius, though its bars keep to the screen's.
        let small = ScreenCorner.radius(window)
        window.isHidden = true
        window = UIWindow(windowScene: window.windowScene!)
        window.rootViewController = UIViewController(); window.isHidden = false
        pump(0.1)
        let root = window.rootViewController!.view!, whole = CGRect(origin: .zero, size: window.bounds.size)
        print("CORNER radius \(ScreenCorner.radius(window)) window \(window.frame), of the small one \(small)")
        for frame in [whole, whole.insetBy(dx: 1, dy: 1), whole.insetBy(dx: 40, dy: 40), whole.inset(by: UIEdgeInsets(top: 100, left: 0, bottom: 0, right: 0)),
                      whole.inset(by: UIEdgeInsets(top: 0, left: 0, bottom: 30, right: 0)), whole.inset(by: UIEdgeInsets(top: 0, left: 20, bottom: 0, right: 20)),
                      whole.inset(by: UIEdgeInsets(top: 0, left: 80, bottom: 0, right: 80))] {
            for vertical in [true, false] {
                let long = vertical ? frame.height : frame.width, content = long * 3
                let v = UIScrollView(frame: frame)
                v.contentInsetAdjustmentBehavior = .never; v.automaticallyAdjustsScrollIndicatorInsets = false
                v.contentSize = vertical ? CGSize(width: frame.width, height: content) : CGSize(width: content, height: frame.height)
                root.addSubview(v)
                let scroll = ScrollState()
                let view = try XCTUnwrap(ComposeView(frame: frame) {
                    if vertical { Column(Modifier.empty.fillMaxSize().verticalScroll(scroll)) { Box(Modifier.empty.fillMaxWidth().height(content)) {} } }
                    else { Row(Modifier.empty.fillMaxSize().horizontalScroll(scroll)) { Box(Modifier.empty.fillMaxHeight().width(content)) {} } }
                })
                root.addSubview(view)
                defer { v.removeFromSuperview(); view.removeFromSuperview() }
                pump(0.2)
                scroll.setScrollInProgress(true)
                for at in [long / 2, long, content - long - 10] {
                    _ = scroll.dispatchRawDelta(at - scroll.value)
                    for _ in 0..<2 {
                        v.flashScrollIndicators(); v.contentOffset = vertical ? CGPoint(x: 0, y: at) : CGPoint(x: at, y: 0)
                        v.layoutIfNeeded(); pump()
                    }
                    let ours = try bar(view).thumb, theirs = try XCTUnwrap(nativeBar(v, vertical: vertical)).offsetBy(dx: -frame.minX, dy: -frame.minY)
                    print("CORNER \(frame) vertical \(vertical) at \(at) ours \(ours) UIKit \(theirs)")
                    let a = vertical ? (ours.minY, ours.maxY, theirs.minY, theirs.maxY) : (ours.minX, ours.maxX, theirs.minX, theirs.maxX)
                    XCTAssertEqual(a.0, a.2, accuracy: 0.6, "\(frame) vertical \(vertical)")
                    XCTAssertEqual(a.1, a.3, accuracy: 0.6, "\(frame) vertical \(vertical)")
                }
            }
        }
    }

    /// The bar stands still while the large title goes; the title's way counts as scrolled.
    func testBarStandsStillUnderALargeTitle() throws {
        let scroll = ScrollState()
        let view = try shown { NavigationStack { NavigationTitle("Movies", displayMode: .large); ScrollView(state: scroll) { Box(Modifier.empty.fillMaxWidth().height(3000)) {} } } }
        scroll.setScrollInProgress(true)
        let b = try bar(view), title = try XCTUnwrap(b.element.title)
        func onScreen() throws -> CGRect { try XCTUnwrap(try bar(view).thumbInRoot) }
        _ = scroll.dispatchRawDelta(1)
        let all = title()
        XCTAssertGreaterThan(all.height, 40)
        let gone = try onScreen()
        _ = scroll.dispatchRawDelta(-1); pump(0.1)
        print("TITLE height \(all.height) scrolled 1: \(gone), at rest: \(try onScreen()) gone \(title().gone)")
        XCTAssertEqual(try onScreen().minY, gone.minY, accuracy: 12, "only the title's 52 of 3000, not 52 on the screen")
        _ = scroll.dispatchRawDelta(5000)
        XCTAssertEqual(try onScreen().maxY, Self.size.height - 3 - ScreenCorner.radius(window), accuracy: 0.6, "to the end, on the screen")
        let hold = try XCTUnwrap(try bar(view).scrubTarget())
        XCTAssertEqual(hold.midY, try onScreen().midY, accuracy: 0.6, "it can be held where it is drawn")
        // Held and dragged to the top: the page's top.
        b.beginScrub(finger: hold.midY); b.moveScrub(finger: -1000); b.endScrub()
        XCTAssertEqual(scroll.value, 0, accuracy: 0.5)
    }

    func testContentThatGrows() throws {
        let scroll = ScrollState(), height = mutableStateOf(CGFloat(1000)), count = mutableStateOf(20), list = LazyListState()
        let view = try shown { Column(Modifier.empty.fillMaxSize().verticalScroll(scroll)) { Box(Modifier.empty.fillMaxWidth().height(height.value)) {} } }
        scroll.setScrollInProgress(true)
        _ = scroll.dispatchRawDelta(200)
        let before = try bar(view).thumb
        height.value = 4000
        pump(0.05)
        let after = try bar(view).thumb
        XCTAssertLessThan(after.height, before.height * 0.5, "shorter as soon as the content is longer, without another scroll")
        view.removeFromSuperview()
        let other = try shown { LazyColumn(Modifier.empty.fillMaxSize(), state: list) { $0.items(count: count.value) { i in Box(Modifier.empty.fillMaxWidth().height(Self.height(i))) {} } } }
        list.setScrollInProgress(true)
        for _ in 0..<40 { _ = list.scrollBy(100); _ = try bar(other) }
        let place = try XCTUnwrap(list.extent?()).position
        count.value = 60
        pump(0.05); _ = try bar(other)
        XCTAssertEqual(try XCTUnwrap(list.extent?()).position, place, accuracy: 0.5, "more rows below: still where it was")
        XCTAssertGreaterThan(try XCTUnwrap(list.extent?()).content, Self.top(40))
    }

    /// The tree against plain sums.
    func testLineLengths() {
        var rng = TreeTestRandom(11)      // seeded, so a failing case can be run again
        for _ in 0..<200 {
            var l = LineLengths(), n = Int.random(in: 1...60, using: &rng), ids = Array(0..<n), next = n
            var truth: [Int: Double] = [:]
            l.reset(n)
            for _ in 0..<60 {
                if Int.random(in: 0..<8, using: &rng) == 0 {
                    if Bool.random(using: &rng) { ids.insert(next, at: Int.random(in: 0...ids.count, using: &rng)); next += 1 }
                    else if ids.count > 1 { truth[ids.remove(at: Int.random(in: 0..<ids.count, using: &rng))] = nil }
                    n = ids.count
                    l.adopt(n, key: { ids[$0] }, line: { k in ids.firstIndex { AnyHashable($0) == k } })
                } else {
                    let i = Int.random(in: 0..<n, using: &rng), s = Double(Int.random(in: 0...400, using: &rng))
                    l.set(i, s, key: ids[i]); truth[ids[i]] = s
                }
                guard !truth.isEmpty else { continue }
                l.updateEstimate()
                let mean = truth.values.reduce(0, +) / Double(truth.count), k = Int.random(in: 0...n, using: &rng)
                XCTAssertEqual(l.start(k, spacing: 8), ids[0..<k].reduce(0) { $0 + (truth[$1] ?? mean) + 8 }, accuracy: 1e-6)
                let p = Double.random(in: 0...max(1, l.length(spacing: 8)), using: &rng), at = l.line(at: p, spacing: 8)
                XCTAssertEqual(l.start(at.line, spacing: 8) + at.offset, p, accuracy: 1e-6)
            }
        }
    }
}
#endif
