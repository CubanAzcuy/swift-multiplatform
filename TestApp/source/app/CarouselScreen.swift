import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

private let carouselCases = ["Browse", "Uncontained", "Hero", "Parallax", "Segmented", "Swipe", "Label", "Old names"]
private let cardColors = [Color(0.40, 0.31, 0.64), Color(0.49, 0.32, 0.38), Color(0.22, 0.45, 0.42), Color(0.55, 0.40, 0.18),
                          Color(0.25, 0.36, 0.60), Color(0.60, 0.27, 0.25), Color(0.30, 0.46, 0.24), Color(0.38, 0.36, 0.44)]
private let segments = ["Day", "Week", "Month"]
private let extras = ["Walk", "Bus", "Car"]

/// Carousels, segmented buttons, swipe to dismiss, labels, the drag handle and the old names, one at a time.
@Composable
func CarouselScreen() {
    let shown = rememberSaveable { mutableStateOf(0) }, rtl = remember { mutableStateOf(false) }
    Column(Modifier.empty.fillMaxSize()) {
        Row(Modifier.empty.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(horizontal: 8), spacing: 6) {
            FilterChip(selected: rtl.value, onClick: { rtl.value.toggle() }, label: { SwiftMultiplatform.Text("Right to left") })
            for i in 0..<carouselCases.count {
                key(i) { FilterChip(selected: shown.value == i, onClick: { shown.value = i }, label: { SwiftMultiplatform.Text(carouselCases[i]) }) }
            }
        }
        CompositionLocalProvider(LocalLayoutDirection.provides(rtl.value ? .rtl : .ltr)) {
            Column(Modifier.empty.fillMaxWidth().weight(1).verticalScroll(rememberScrollState()).padding(vertical: 12), spacing: 16) {
                key(shown.value) {
                    switch shown.value {
                    case 0: BrowseCase()
                    case 1: UncontainedCase()
                    case 2: HeroCase()
                    case 3: ParallaxCase()
                    case 4: SegmentedCase()
                    case 5: SwipeCase()
                    case 6: LabelCase()
                    default: OldNamesCase()
                    }
                }
            }
        }
    }
}

@Composable
private func Card(_ scope: CarouselItemScope, _ i: Int) {
    let info = scope.carouselItemDrawInfo
    Box(Modifier.empty.fillMaxWidth().height(205).maskClip(scope, .rounded(28)).background(cardColors[i % cardColors.count])
            .clickable {}, contentAlignment: .bottomStart) {
        // Fades as the item gets small; read while drawing.
        SwiftMultiplatform.Text("Item \(i)", modifier: Modifier.empty.padding(16).graphicsLayer { g in
            let range = max(1, info.maxSize - info.minSize)
            g.alpha = min(max((info.size - info.minSize) / range, 0), 1)
        }, color: .white)
    }
}

@Composable
private func BrowseCase() {
    let state = rememberCarouselState { 10 }, multi = rememberCarouselState { 10 }
    let scope = rememberCoroutineScope()
    SwiftMultiplatform.Text("Multi-browse, one item a fling", modifier: Modifier.empty.padding(horizontal: 16))
    HorizontalMultiBrowseCarousel(state: state, preferredItemWidth: 186, Modifier.empty.fillMaxWidth().height(205), itemSpacing: 8,
                                  contentPadding: EdgeInsets(horizontal: 16)) { item, i in Card(item, i) }
    Row(Modifier.empty.padding(horizontal: 16), spacing: 8) {
        SwiftMultiplatform.TextButton(onClick: { scope.launch { await state.animateScrollToItem(0) } }) { SwiftMultiplatform.Text("First") }
        SwiftMultiplatform.TextButton(onClick: { scope.launch { await state.animateScrollToItem(5) } }) { SwiftMultiplatform.Text("Animate to 5") }
        SwiftMultiplatform.TextButton(onClick: { state.scrollToItem(9) }) { SwiftMultiplatform.Text("Jump to last") }
    }
    SwiftMultiplatform.Text("Current item \(state.currentItem)", modifier: Modifier.empty.padding(horizontal: 16))
    SwiftMultiplatform.Text("Flings across several, with a border", modifier: Modifier.empty.padding(horizontal: 16))
    HorizontalMultiBrowseCarousel(state: multi, preferredItemWidth: 120, Modifier.empty.fillMaxWidth().height(160), itemSpacing: 8,
                                  flingBehavior: CarouselDefaults.multiBrowseFlingBehavior(state: multi),
                                  contentPadding: EdgeInsets(horizontal: 16)) { item, i in
        Box(Modifier.empty.fillMaxWidth().height(160).maskClip(item, .rounded(16)).background(cardColors[i % cardColors.count])
                .maskBorder(item, BorderStroke(3, .black), .rounded(16)), contentAlignment: .center) {
            SwiftMultiplatform.Text("\(i)", color: .white)
        }
    }
}

@Composable
private func UncontainedCase() {
    let state = rememberCarouselState { 10 }, padded = rememberCarouselState { 10 }
    SwiftMultiplatform.Text("Uncontained, 186 wide, no snapping", modifier: Modifier.empty.padding(horizontal: 16))
    HorizontalUncontainedCarousel(state: state, itemWidth: 186, Modifier.empty.fillMaxWidth().height(205), itemSpacing: 8,
                                  contentPadding: EdgeInsets(horizontal: 16)) { item, i in Card(item, i) }
    SwiftMultiplatform.Text("No spacing or padding", modifier: Modifier.empty.padding(horizontal: 16))
    HorizontalUncontainedCarousel(state: padded, itemWidth: 140, Modifier.empty.fillMaxWidth().height(205)) { item, i in Card(item, i) }
}

@Composable
private func HeroCase() {
    let state = rememberCarouselState { 10 }, two = rememberCarouselState { 2 }
    SwiftMultiplatform.Text("Centered hero", modifier: Modifier.empty.padding(horizontal: 16))
    HorizontalCenteredHeroCarousel(state: state, Modifier.empty.fillMaxWidth().height(205), itemSpacing: 8,
                                   contentPadding: EdgeInsets(horizontal: 16)) { item, i in Card(item, i) }
    SwiftMultiplatform.Text("Current item \(state.currentItem)", modifier: Modifier.empty.padding(horizontal: 16))
    SwiftMultiplatform.Text("Two items (start aligned)", modifier: Modifier.empty.padding(horizontal: 16))
    HorizontalCenteredHeroCarousel(state: two, Modifier.empty.fillMaxWidth().height(160), itemSpacing: 8) { item, i in Card(item, i) }
}

@Composable
private func ParallaxCase() {
    let list = rememberLazyListState()
    let effect = remember { CarouselParallaxScrollEffectState(state: list) }
    let widths: [CGFloat] = [260, 120, 200, 160, 300, 140, 220, 180]
    SwiftMultiplatform.Text("Parallax on a LazyRow", modifier: Modifier.empty.padding(horizontal: 16))
    LazyRow(Modifier.empty.fillMaxWidth().height(180), state: list, horizontalArrangement: .spacedBy(8)) { scope in
        scope.items(count: widths.count) { i in
            Box(Modifier.empty.size(widths[i], 180).carouselParallaxScrollEffect(index: i, state: effect, shape: .rounded(24),
                                                                                  border: BorderStroke(2, .black))
                    .background(cardColors[i % cardColors.count]), contentAlignment: .center) {
                SwiftMultiplatform.Text("Parallax \(i)", color: .white)
            }
        }
    }
}

@Composable
private func SegmentedCase() {
    let single = remember { mutableStateOf(0) }, multi = remember { mutableStateOf(Set<Int>([1])) }
    Column(Modifier.empty.fillMaxWidth().padding(horizontal: 16), spacing: 20) {
        SingleChoiceSegmentedButtonRow {  row in
            for i in 0..<segments.count {
                key(i) {
                    row.SegmentedButton(selected: single.value == i, onClick: { single.value = i },
                                        shape: SegmentedButtonDefaults.itemShape(index: i, count: segments.count)) { SwiftMultiplatform.Text(segments[i]) }
                }
            }
        }
        MultiChoiceSegmentedButtonRow { row in
            for i in 0..<extras.count {
                key(i) {
                    row.SegmentedButton(checked: multi.value.contains(i), onCheckedChange: { on in
                        if on { multi.value.insert(i) } else { multi.value.remove(i) }
                    }, shape: SegmentedButtonDefaults.itemShape(index: i, count: extras.count)) { SwiftMultiplatform.Text(extras[i]) }
                }
            }
        }
        SingleChoiceSegmentedButtonRow(Modifier.empty.fillMaxWidth()) { row in
            for i in 0..<segments.count {
                key(i) {
                    row.SegmentedButton(selected: single.value == i, onClick: { single.value = i },
                                        shape: SegmentedButtonDefaults.itemShape(index: i, count: segments.count), enabled: i != 2,
                                        icon: {}) { SwiftMultiplatform.Text(segments[i]) }
                }
            }
        }
        SwiftMultiplatform.Text("Full width, no icons, last disabled")
    }
}

@Composable
private func SwipeCase() {
    let round = remember { mutableStateOf(0) }, last = remember { mutableStateOf("Swipe a row") }
    let names = ["Both ways", "Start to end only", "End to start only"]
    for i in 0..<names.count {
        key(i, round.value) {
            let state = rememberSwipeToDismissBoxState()
            let scheme = MaterialThemeValues.colorScheme
            SwipeToDismissBox(state: state, backgroundContent: {
                Box(Modifier.empty.fillMaxSize().background(state.dismissDirection == .endToStart ? scheme.errorContainer : scheme.primaryContainer),
                    contentAlignment: state.dismissDirection == .endToStart ? .centerEnd : .centerStart) {
                    SwiftMultiplatform.Text(state.dismissDirection == .endToStart ? "Delete" : "Done", modifier: Modifier.empty.padding(horizontal: 20))
                }
            }, modifier: Modifier.empty.fillMaxWidth(), enableDismissFromStartToEnd: i != 2, enableDismissFromEndToStart: i != 1,
               onDismiss: { last.value = "\(names[i]): dismissed \($0 == .startToEnd ? "start to end" : "end to start")" }) {
                Box(Modifier.empty.fillMaxWidth().height(64).background(scheme.surfaceContainerHigh), contentAlignment: .centerStart) {
                    SwiftMultiplatform.Text(names[i], modifier: Modifier.empty.padding(horizontal: 20))
                }
            }
        }
    }
    SwiftMultiplatform.Text(last.value, modifier: Modifier.empty.padding(horizontal: 16))
    SwiftMultiplatform.TextButton(onClick: { round.value += 1; last.value = "Swipe a row" }) { SwiftMultiplatform.Text("Reset") }
}

@Composable
private func LabelCase() {
    let source = remember { MutableInteractionSource() }, offset = remember { mutableStateOf(CGFloat(0)) }
    Column(Modifier.empty.fillMaxWidth().padding(horizontal: 16), spacing: 24, horizontalAlignment: .center) {
        Spacer(Modifier.empty.height(32))
        Label(label: { $0.PlainTooltip { SwiftMultiplatform.Text("Shown while held") } }, interactionSource: source) {
            SwiftMultiplatform.Button(onClick: {}, interactionSource: source) { SwiftMultiplatform.Text("Press and hold") }
        }
        Spacer(Modifier.empty.height(16))
        Label(label: { $0.PlainTooltip { SwiftMultiplatform.Text("Always shown") } }, isPersistent: true) { SwiftMultiplatform.Text("Persistent label") }
        SwiftMultiplatform.Text("Vertical drag handle: press it, or drag it sideways")
        let handle = remember { MutableInteractionSource() }
        let drag = rememberDraggableState { offset.value += $0 }
        let rtl = LocalLayoutDirection.current == .rtl      // `offset` mirrors, so the finger is read mirrored too
        Box(Modifier.empty.fillMaxWidth().height(120), contentAlignment: .center) {
            VerticalDragHandle(Modifier.empty.offset { CGPoint(x: offset.value, y: 0) }.draggable(drag, orientation: .horizontal, interactionSource: handle, reverseDirection: rtl),
                               interactionSource: handle)
        }
    }
}

@Composable
private func OldNamesCase() {
    let fixed = remember { mutableStateOf(0) }, scrolled = remember { mutableStateOf(0) }
    SwiftMultiplatform.Text("Divider", modifier: Modifier.empty.padding(horizontal: 16))
    Divider()
    TabRow(selectedTabIndex: fixed.value) {
        for i in 0..<3 { key(i) { Tab(selected: fixed.value == i, onClick: { fixed.value = i }, text: { SwiftMultiplatform.Text(segments[i]) }) } }
    }
    ScrollableTabRow(selectedTabIndex: scrolled.value) {
        for i in 0..<10 { key(i) { Tab(selected: scrolled.value == i, onClick: { scrolled.value = i }, text: { SwiftMultiplatform.Text("Tab number \(i)") }) } }
    }
}
