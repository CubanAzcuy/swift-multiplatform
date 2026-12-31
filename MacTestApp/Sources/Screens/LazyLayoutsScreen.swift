#if canImport(UIKit)
import UIKit
#endif
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

/// LazyColumn sticky headers, LazyRow, LazyVerticalGrid (fixed + adaptive + spans), LazyHorizontalGrid and
/// reverseLayout on the shared lazy engine. `MC_LAZYMODE=0…4` opens a mode directly.
@Composable
func LazyLayoutsScreen() {
    let mode = remember { mutableStateOf(Int(ProcessInfo.processInfo.environment["MC_LAZYMODE"] ?? "") ?? 0) }
    let names = ["Sticky", "Row", "Grid", "HGrid", "Reverse", "Pager", "Refresh", "Animate", "Stagger", "Custom"]
    Column(Modifier.fillMaxSize().padding(pagePadding), spacing: 12) {
        ScreenHeader(title: "Lazy layouts", subtitle: "One engine: lists, rows, grids with spans, sticky headers.")
        ModeButtons {
            for (i, n) in names.enumerated() {
                Button(mode.value == i ? "● \(n)" : n) { mode.value = i }
            }
        }
        switch mode.value {
        case 0: StickyDemo()
        case 1: RowDemo()
        case 2: GridDemo()
        case 3: HGridDemo()
        case 4: ReverseDemo()
        case 5: PagerDemo()
        case 6: RefreshDemo()
        case 7: AnimateDemo()
        case 8: StaggerDemo()
        default: CustomLazyDemo()
        }
    }
}

@Composable
func StickyDemo() {
    let st = rememberLazyListState()
    ScrollStress(st)
    LazyColumn(Modifier.fillMaxWidth().weight(1), state: st) { scope in
        for section in 0..<30 {
            scope.stickyHeader(key: "h\(section)", contentType: "header") {
                Text("Section \(section)", modifier: Modifier.fillMaxWidth().background(.cardHigh).padding(horizontal: 12, vertical: 8),
                     size: 15, role: .semibold)
            }
            scope.items(count: 6, key: { "s\(section)-\($0)" }, contentType: { _ in "row" }) { i in
                Text("Item \(section).\(i)", modifier: Modifier.fillMaxWidth().padding(horizontal: 12, vertical: 12), size: 16)
            }
        }
    }
}

@Composable
func RowDemo() {
    let rowState = rememberLazyListState()
    ScrollStress(rowState)
    Column(Modifier.fillMaxWidth().weight(1), spacing: 16) {
        RowPosition(state: rowState)
        LazyRow(Modifier.fillMaxWidth(), state: rowState, contentPadding: EdgeInsets(left: 16, top: 0, right: 16, bottom: 0),
                horizontalArrangement: .spacedBy(10), verticalAlignment: .center,
                flingBehavior: rememberSnapFlingBehavior(lazyListState: rowState, snapPosition: .start)) { scope in
            scope.items(count: 1000, key: { $0 }) { i in
                Box(Modifier.size(96, i % 3 == 0 ? 120 : 90)
                        .background(Color(Float(i % 7) / 7, 0.4, 0.7), cornerRadius: 14), contentAlignment: .center) {
                    Text("\(i)", size: 22, role: .semibold, color: .white)
                }
            }
        }
        Text("Nested: LazyRow per LazyColumn item", size: 13, color: .secondaryText)
        LazyColumn(Modifier.fillMaxWidth().weight(1), spacing: 12) { scope in
            scope.items(count: 50, key: { $0 }) { r in
                LazyRow(Modifier.fillMaxWidth(), horizontalArrangement: .spacedBy(8)) { s in
                    s.items(count: 30, key: { $0 }) { c in
                        Box(Modifier.size(64, 48).background(Color(0.25, Float(c % 10) / 10, Float(r % 5) / 5), cornerRadius: 8),
                            contentAlignment: .center) { Text("\(r).\(c)", size: 12, color: .white) }
                    }
                }
            }
        }
    }
}

@Composable
func GridDemo() {
    let st = rememberLazyGridState()
    ScrollStress(st)
    LazyVerticalGrid(columns: .adaptive(minSize: 90), Modifier.fillMaxWidth().weight(1), state: st,
                     verticalArrangement: .spacedBy(8), horizontalArrangement: .spacedBy(8)) { scope in
        scope.item(key: "title", span: { GridItemSpan($0.maxLineSpan) }) {
            Text("Adaptive grid (min 90) — full-span header", modifier: Modifier.padding(vertical: 6), size: 15, role: .semibold)
        }
        scope.items(Array(0..<500), key: { $0 }, span: { sc, i in GridItemSpan(i % 11 == 0 ? 2 : 1) }) { i in
            let wide = i % 11 == 0
            let color: Color = wide ? .blue : Color(0.3, 0.3, Float(i % 9) / 9 + 0.1)
            let label = wide ? "span 2 · \(i)" : "\(i)"
            Box(Modifier.fillMaxWidth().height(80).background(color, cornerRadius: 10), contentAlignment: .center) {
                Text(label, size: 15, color: .white)
            }
        }
    }
}

@Composable
func HGridDemo() {
    let st = rememberLazyGridState()
    ScrollStress(st)
    LazyHorizontalGrid(rows: .fixed(3), Modifier.fillMaxWidth().height(300), state: st,
                       horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8)) { scope in
        scope.items(count: 300, key: { $0 }) { i in
            Box(Modifier.width(110).fillMaxHeight().background(Color(Float(i % 5) / 5, 0.5, 0.4), cornerRadius: 10),
                contentAlignment: .center) { Text("\(i)", size: 17, color: .white) }
        }
    }
}

@Composable
func ReverseDemo() {
    let st = rememberLazyListState()
    ScrollStress(st)
    LazyColumn(Modifier.fillMaxWidth().weight(1), state: st, spacing: 6, reverseLayout: true) { scope in
        scope.items(count: 200, key: { $0 }) { i in
            Text("Message \(i)\(i == 0 ? " (newest, at bottom)" : "")",
                 modifier: Modifier.fillMaxWidth().background(.card, cornerRadius: 10).padding(12), size: 16)
        }
    }
}

@Composable
func PagerDemo() {
    let pager = rememberPagerState { 10 }
    ScrollStress(pager.listState)
    let scope = rememberCoroutineScope()
    Column(Modifier.fillMaxWidth().weight(1), spacing: 12) {
        PagerPosition(pager: pager)
        HorizontalPager(state: pager, Modifier.fillMaxWidth().height(360), pageSpacing: 12) { page in
            Box(Modifier.fillMaxSize().background(Color(Float(page) / 10, 0.45, 0.8 - Float(page) / 20), cornerRadius: 20),
                contentAlignment: .center) {
                if page == 2 {
                    // Nested: a vertical pager inside a horizontal page.
                    let inner = rememberPagerState { 3 }
                    VerticalPager(state: inner, Modifier.fillMaxSize().padding(24)) { p in
                        Box(Modifier.fillMaxSize().background(Color(0.1, 0.1, 0.1, 0.35), cornerRadius: 14), contentAlignment: .center) {
                            Text("page 2 · inner \(p)", size: 24, role: .semibold, color: .white)
                        }
                    }
                } else {
                    Text("Page \(page)", size: 34, role: .semibold, color: .white)
                }
            }
        }
        Row(spacing: 6) {
            for i in 0..<10 {
                Box(Modifier.size(i == pager.currentPage ? 10 : 7).background(i == pager.currentPage ? .white : .gray, cornerRadius: 5))
            }
        }
        FlowRow(horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8)) {
            Button("Prev") { _ = scope.launch { await pager.animateScrollToPage(pager.currentPage - 1) } }
            Button("Next") { _ = scope.launch { await pager.animateScrollToPage(pager.currentPage + 1) } }
            Button("Page 7") { _ = scope.launch { await pager.animateScrollToPage(7) } }
            Button("Jump 0") { pager.scrollToPage(0) }
        }
    }
}

@Composable
func RefreshDemo() {
    let refreshing = remember { mutableStateOf(false) }
    let rows = remember { mutableStateOf(Array(0..<40)) }
    let scope = rememberCoroutineScope()
    let refresh = {
        refreshing.value = true
        _ = scope.launch {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            rows.value.insert((rows.value.first ?? 0) - 1, at: 0)
            refreshing.value = false
        }
    }
    #if os(Linux)
    // A mouse drag doesn't scroll on a desktop, so it can't pull either.
    Button("Refresh") { refresh() }
    #endif
    PullToRefreshBox(isRefreshing: refreshing.value, onRefresh: refresh, Modifier.fillMaxWidth().weight(1)) {
        LazyColumn(Modifier.fillMaxSize(), spacing: 6) { s in
            s.items(rows.value, key: { $0 }) { i in
                Text(i < 0 ? "New row \(-i) (refreshed)" : "Row \(i)",
                     modifier: Modifier.fillMaxWidth().background(i < 0 ? .blue : .card, cornerRadius: 10).padding(14), size: 16)
            }
        }
    }
}

@Composable
func AnimateDemo() {
    let items = remember { mutableStateOf(Array(0..<12)) }
    let next = remember { mutableStateOf(100) }
    Column(Modifier.fillMaxWidth().weight(1), spacing: 10) {
        FlowRow(horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8)) {
            Button("Shuffle") { items.value.shuffle() }
            Button("Insert @1") { items.value.insert(next.value, at: min(1, items.value.count)); next.value += 1 }
            Button("Remove @1") { if items.value.count > 1 { items.value.remove(at: 1) } }
            Button("Reverse") { items.value.reverse() }
        }
        LazyColumn(Modifier.fillMaxWidth().weight(1), spacing: 6) { s in
            s.items(items.value, key: { $0 }) { i in
                Text(i >= 100 ? "Inserted \(i)" : "Item \(i)",
                     modifier: Modifier.animateItem().fillMaxWidth()
                        #if canImport(UIKit)
                        .contextMenu { [
                            .action("Move to top", systemImage: "arrow.up.to.line") { if let k = items.value.firstIndex(of: i) { items.value.remove(at: k); items.value.insert(i, at: 0) } },
                            .submenu("Share", systemImage: "square.and.arrow.up", [.action("Copy") {}, .action("Message", systemImage: "message") {}]),
                            .section([.action("Delete", systemImage: "trash", destructive: true) { items.value.removeAll { $0 == i } }])
                        ] }
                        #endif
                        .background(i >= 100 ? .blue : .card, cornerRadius: 10).padding(14),
                     size: 16)
            }
        }
    }
}

@Composable
func StaggerDemo() {
    let st = rememberLazyStaggeredGridState()
    ScrollStress(st)
    LazyVerticalStaggeredGrid(columns: .fixed(2), Modifier.fillMaxWidth().weight(1), state: st,
                              verticalItemSpacing: 8, horizontalArrangement: .spacedBy(8)) { scope in
        scope.items(Array(0..<2000), key: { $0 }, span: { $0 % 10 == 0 ? .fullLine : .singleLane }) { i in
            let h = i % 10 == 0 ? CGFloat(44) : CGFloat(60 + (i * 37) % 140)
            Box(Modifier.fillMaxWidth().height(h).background(Color(Float(i % 6) / 6, 0.35, 0.6), cornerRadius: 12), contentAlignment: .center) {
                Text("\(i) · \(Int(h))", size: 15, color: .white)
            }
        }
    }
}

/// A custom LazyLayout: 10,000 bricks in alternating 3/2 rows; only visible rows are composed.
final class BrickProvider: LazyLayoutItemProvider {
    var itemCount: Int { 10_000 }
    func Item(_ index: Int, key: AnyHashable) {
        Box(Modifier.fillMaxSize().background(Color(0.3, Float(index % 7) / 7, 0.5), cornerRadius: 8), contentAlignment: .center) {
            Text("\(index)", size: 14, color: .white)
        }
    }
    func getKey(_ index: Int) -> AnyHashable { index }
}

// The readouts are composables of their own: read in the demo's body, each pixel scrolled would run the whole case again.
@Composable
func RowPosition(state: LazyListState) {
    Text("LazyRow, 1,000 cards (contentPadding 16, spacedBy 10), snap to start · first \(state.firstVisibleItemIndex)+\(Int(state.firstVisibleItemScrollOffset))",
         size: 13, color: .secondaryText)
}

@Composable
func PagerPosition(pager: PagerState) {
    Text("current \(pager.currentPage) · settled \(pager.settledPage) · target \(pager.targetPage) · offset \(String(format: "%.2f", Double(pager.currentPageOffsetFraction)))",
         size: 14, role: .mono, color: .secondaryText)
    Text(pager.listState.layoutInfo.visibleItemsInfo.map { "\($0.index):\(Int($0.offset))/\(Int($0.size))" }.joined(separator: " ")
         + " vp \(Int(pager.listState.layoutInfo.viewportSize.width)) first \(pager.listState.firstVisibleItemIndex)+\(Int(pager.listState.firstVisibleItemScrollOffset))",
         size: 12, role: .mono, color: .secondaryText)
}

@Composable
func BrickPosition(offset: MutableState<CGFloat>, composed: MutableState<Int>) {
    Text("LazyLayout · offset \(Int(offset.value)) · measured last pass: \(composed.value)", size: 13, role: .mono, color: .secondaryText)
}

/// How far the bricks scroll, as the last measure found it.
private final class BrickEnd { var offset = CGFloat.greatestFiniteMagnitude }

@Composable
func CustomLazyDemo() {
    let offset = remember { mutableStateOf(CGFloat(0)) }
    let composed = remember { mutableStateOf(0) }
    let provider = remember { BrickProvider() }
    let end = remember { BrickEnd() }
    let scroll = rememberScrollableState { d in
        let old = offset.value
        offset.value = min(max(0, old + d), end.offset)
        return offset.value - old
    }
    BrickPosition(offset: offset, composed: composed)
    LazyLayout(itemProvider: { provider }, Modifier.fillMaxWidth().weight(1).clipToBounds()
                .scrollable(scroll, orientation: .vertical, reverseDirection: true)) { scope, c in
        let rowH: CGFloat = 64, gap: CGFloat = 8
        let w = c.maxW, h = c.maxH
        // Five bricks make two rows; the last row ends the scroll.
        end.offset = max(0, CGFloat(provider.itemCount / 5 * 2) * (rowH + gap) - gap - h)
        let first = Int(offset.value / (rowH + gap))
        let last = Int((offset.value + h) / (rowH + gap))
        var placed: [(Placeable, CGFloat, CGFloat)] = []
        for row in first...last {
            let cols = row % 2 == 0 ? 3 : 2
            let base = (row / 2) * 5 + (row % 2 == 0 ? 0 : 3)
            let cw = (w - gap * CGFloat(cols - 1)) / CGFloat(cols)
            for col in 0..<cols where base + col < provider.itemCount {
                let p = scope.measure(base + col, Constraints(minW: cw, maxW: cw, minH: rowH, maxH: rowH))
                for pl in p { placed.append((pl, CGFloat(col) * (cw + gap), CGFloat(row) * (rowH + gap) - offset.value)) }
            }
        }
        let count = placed.count
        DispatchQueue.main.async { if Snapshot.withoutReadObservation({ composed.value }) != count { composed.value = count } }
        return scope.layout(w, h) { ps in for (p, x, y) in placed { _ = ps; p.place(x: x, y: y) } }
    }
}
