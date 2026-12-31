#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

/// SwiftUI's `PageTabViewStyle.IndexDisplayMode`.
public enum PageIndexDisplayMode: Hashable { case automatic, always, never }

/// `TabView(style: .page)`: its tabs side by side, a swipe apart, with dots at the bottom.
func PageTabs(entries: [TabRegistry.Entry], selection b: Binding<Int>, dots: PageIndexDisplayMode, modifier: Modifier, file: StaticString, line: UInt, column: UInt) {
    let count = rememberUpdatedState(entries.count, file: file, line: line, column: column)
    let pager = rememberPagerState(initialPage: b.wrappedValue, file: file, line: line, column: column) { count.value }
    let selected = b.wrappedValue
    LaunchedEffect(selected, file: file, line: line, column: column) { _ in
        if pager.currentPage != selected { await pager.animateScrollToPage(selected) }
    }
    let rests = !pager.isScrollInProgress, page = pager.currentPage
    LaunchedEffect(rests ? page : -1, file: file, line: line, column: column) { _ in if rests, b.value != page { b.wrappedValue = page } }
    Box(modifier.fillMaxSize()) {
        HorizontalPager(state: pager, Modifier.fillMaxSize(), beyondViewportPageCount: 1, file: file, line: line, column: column) { i in
            if i < entries.count { Box(Modifier.fillMaxSize(), contentAlignment: .center) { entries[i].content() } }
        }
        if dots == .always || (dots == .automatic && entries.count > 1) {
            PageControl(numberOfPages: entries.count, currentPage: Binding(get: { page }, set: { b.wrappedValue = $0 }),
                        modifier: Modifier.align(.bottomCenter).padding(bottom: WindowInsets.navigationBars.bottom + PageTabsLook.bottom),
                        currentPageIndicatorTint: Color(1, 1, 1), pageIndicatorTint: Color(1, 1, 1, 0.45), file: file, line: line, column: column)
        }
    }
}
enum PageTabsLook { static let bottom: CGFloat = 12 }
#endif
