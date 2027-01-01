/*
 * Copyright 2023 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: cases from PaneScaffoldDirectiveTest, ThreePaneScaffoldValueTest, PaneMotionTest and
// ListDetailPaneScaffoldNavigatorTest, plus headless layout tests of one, two and three panes.
#if os(Linux)
import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformMaterial3

private typealias CGFloat = Double

private typealias Role = ThreePaneScaffoldRole
private let hide = ThreePaneScaffoldAdaptStrategies(primaryPaneAdaptStrategy: .Hide, secondaryPaneAdaptStrategy: .Hide, tertiaryPaneAdaptStrategy: .Hide)

private func info(_ width: Int, _ height: Int, _ posture: Posture = Posture()) -> WindowAdaptiveInfo {
    WindowAdaptiveInfo(windowSizeClass: WindowSizeClass(minWidthDp: width, minHeightDp: height), windowPosture: posture)
}

/// A window of this many dp, as `currentWindowAdaptiveInfoV2` reads it: both sides give a class.
private func window(_ width: Double, _ height: Double, _ folds: [FoldingFeature] = []) -> WindowAdaptiveInfo {
    WindowAdaptiveInfo(windowSizeClass: .computeFromDpSizeV2(DpSize(width: width, height: height)), windowPosture: calculatePosture(folds))
}

/// A Pixel Fold's fold across the middle of its inner screen.
private func fold(_ orientation: FoldingFeature.Orientation, _ state: FoldingFeature.State) -> FoldingFeature {
    let bounds = orientation == .vertical ? Rect(x: 420, y: 0, width: 0, height: 701) : Rect(x: 0, y: 420, width: 701, height: 0)
    return FoldingFeature(bounds: bounds, orientation: orientation, state: state, isSeparating: state == .halfOpened)
}

/// P, S and T are expanded panes; "-" is hidden.
private func shown(_ v: ThreePaneScaffoldValue) -> String {
    [(Role.Primary, "P"), (.Secondary, "S"), (.Tertiary, "T")].map { v[$0.0] == .Expanded ? $0.1 : "-" }.joined()
}

private func value(_ partitions: Int, _ history: [Role], _ strategies: ThreePaneScaffoldAdaptStrategies = hide,
                   vertical: Int = 1) -> ThreePaneScaffoldValue {
    calculateThreePaneScaffoldValue(maxHorizontalPartitions: partitions, adaptStrategies: strategies,
                                    destinationHistory: history.map { ThreePaneScaffoldDestinationItem<Int>(pane: $0) },
                                    maxVerticalPartitions: vertical)
}

final class AdaptiveTests: XCTestCase {
    func testWindowSizeClassBreakpoints() {
        let c = Set(WindowSizeClass.BREAKPOINTS_V1).computeWindowSizeClass(widthDp: 700, heightDp: 500)
        XCTAssertEqual([c.minWidthDp, c.minHeightDp], [600, 480])
        XCTAssertTrue(c.isWidthAtLeastBreakpoint(600))
        XCTAssertFalse(c.isWidthAtLeastBreakpoint(840))
        let wide = Set(WindowSizeClass.BREAKPOINTS_V2).computeWindowSizeClass(widthDp: 1700, heightDp: 1000)
        XCTAssertEqual([wide.minWidthDp, wide.minHeightDp], [1600, 900])
    }

    func testPostureFromFolds() {
        let flat = calculatePosture([])
        XCTAssertFalse(flat.isTabletop)
        XCTAssertTrue(flat.hingeList.isEmpty)
        let tabletop = calculatePosture([FoldingFeature(bounds: Rect(x: 0, y: 400, width: 600, height: 0), orientation: .horizontal,
                                                        state: .halfOpened, isSeparating: true, occlusionType: .none)])
        XCTAssertTrue(tabletop.isTabletop)
        XCTAssertEqual(tabletop.separatingHorizontalHingeBounds.count, 1)
        XCTAssertTrue(tabletop.separatingVerticalHingeBounds.isEmpty)
    }

    func testDirective() {
        let cases: [(Int, Int, [Double])] = [
            (0, 0, [1, 0, 1, 0, 360]), (0, 480, [1, 0, 1, 0, 360]), (600, 900, [1, 0, 2, 24, 360]),
            (840, 900, [2, 24, 1, 0, 360]), (1600, 900, [3, 24, 1, 0, 412]),
        ]
        for (w, h, expected) in cases {
            let d = calculatePaneScaffoldDirective(info(w, h))
            XCTAssertEqual([Double(d.maxHorizontalPartitions), d.horizontalPartitionSpacerSize, Double(d.maxVerticalPartitions),
                            d.verticalPartitionSpacerSize, d.defaultPanePreferredWidth], expected, "\(w)x\(h)")
            XCTAssertEqual(d.defaultPanePreferredHeight, 420)
        }
        let two = calculatePaneScaffoldDirectiveWithTwoPanesOnMediumWidth(info(600, 900))
        XCTAssertEqual([two.maxHorizontalPartitions, two.maxVerticalPartitions], [2, 1])
        XCTAssertEqual(two.horizontalPartitionSpacerSize, 24)
        let tabletop = calculatePaneScaffoldDirective(info(840, 480, Posture(isTabletop: true)))
        XCTAssertEqual(tabletop.maxVerticalPartitions, 2)
    }

    func testHingePolicy() {
        let hinge = HingeInfo(bounds: Rect(x: 400, y: 0, width: 20, height: 800), isFlat: false, isVertical: true,
                              isSeparating: true, isOccluding: false)
        let i = info(840, 480, Posture(hingeList: [hinge]))
        XCTAssertEqual(calculatePaneScaffoldDirective(i).excludedBounds.count, 1)
        XCTAssertEqual(calculatePaneScaffoldDirective(i, verticalHingePolicy: .AvoidOccluding).excludedBounds.count, 0)
        XCTAssertEqual(calculatePaneScaffoldDirective(i, verticalHingePolicy: .AlwaysAvoid).excludedBounds.count, 1)
        XCTAssertEqual(calculatePaneScaffoldDirective(i, verticalHingePolicy: .NeverAvoid).excludedBounds.count, 0)
    }

    func testScaffoldValue() {
        XCTAssertEqual(shown(value(1, [])), "P--")
        XCTAssertEqual(shown(value(1, [.Secondary])), "-S-")
        XCTAssertEqual(shown(value(1, [.Tertiary, .Secondary])), "-S-")
        XCTAssertEqual(shown(value(2, [])), "PS-")
        XCTAssertEqual(shown(value(2, [.Tertiary])), "P-T")
        XCTAssertEqual(shown(value(2, [.Tertiary, .Secondary])), "-ST")
        XCTAssertEqual(shown(value(2, [.Primary, .Tertiary, .Secondary, .Primary, .Tertiary])), "P-T")
    }

    func testScaffoldValueReflow() {
        let under = ThreePaneScaffoldAdaptStrategies(primaryPaneAdaptStrategy: .Hide,
                                                     secondaryPaneAdaptStrategy: .Reflow(.Tertiary), tertiaryPaneAdaptStrategy: .Hide)
        let v = value(1, [.Secondary], under, vertical: 2)
        XCTAssertEqual(v.secondary, .reflowed(reflowUnder: .Tertiary))
        XCTAssertEqual([v.primary, v.tertiary], [.Hidden, .Expanded])

        let primary = ThreePaneScaffoldAdaptStrategies(primaryPaneAdaptStrategy: .Reflow(.Tertiary),
                                                       secondaryPaneAdaptStrategy: .Hide, tertiaryPaneAdaptStrategy: .Hide)
        let reflowed = value(1, [], primary, vertical: 2)
        XCTAssertEqual(reflowed.primary, .reflowed(reflowUnder: .Tertiary))
        XCTAssertEqual(reflowed.tertiary, .Expanded)
        XCTAssertEqual(shown(value(1, [], primary, vertical: 1)), "P--")
        let two = ThreePaneScaffoldAdaptStrategies(primaryPaneAdaptStrategy: .Hide,
                                                   secondaryPaneAdaptStrategy: .Reflow(.Primary), tertiaryPaneAdaptStrategy: .Hide)
        XCTAssertEqual(shown(value(2, [.Primary, .Tertiary, .Secondary], two, vertical: 2)), "-ST")
    }

    func testScaffoldValueLevitate() {
        let strategies = ThreePaneScaffoldAdaptStrategies(primaryPaneAdaptStrategy: .Levitate(alignment: .bottomEnd),
                                                          secondaryPaneAdaptStrategy: .Hide, tertiaryPaneAdaptStrategy: .Hide)
        XCTAssertEqual(shown(value(1, [], strategies)), "-S-")
        let v = value(2, [.Primary], strategies)
        XCTAssertEqual(v.primary, .levitated(alignment: .bottomEnd, scrim: nil))
        XCTAssertEqual([v.secondary, v.tertiary], [.Expanded, .Expanded])
    }

    /// Every change between the eight simple values, as PaneMotionTest expects them.
    func testPaneMotions() {
        let values = ["---", "P--", "-S-", "--T", "PS-", "P-T", "-ST", "PST"].map { s -> ThreePaneScaffoldValue in
            func v(_ c: String) -> PaneAdaptedValue { s.contains(c) ? .Expanded : .Hidden }
            return ThreePaneScaffoldValue(primary: v("P"), secondary: v("S"), tertiary: v("T"))
        }
        let order = ThreePaneScaffoldHorizontalOrder(.Primary, .Secondary, .Tertiary)
        let names: [Character: PaneMotion] = [
            "n": .NoMotion, "a": .AnimateBounds, "r": .EnterFromRight, "l": .EnterFromLeft, "R": .EnterFromRightDelayed,
            "L": .EnterFromLeftDelayed, "x": .ExitToRight, "y": .ExitToLeft, "e": .EnterWithExpand, "s": .ExitWithShrink,
        ]
        let expected = [
            "nnn rnn nrn nnr rrn rnr nrr rrr",
            "xnn ann yrn ynr arn anr yrr arr",
            "nxn lxn nan nyr lan lxR nar lar",
            "nnx lnx nlx nna llx lna nla lla",
            "xxn axn yan yyr aan axR yar aar",
            "xnx anx yRx yna aRx ana yLa aea",
            "nxx lxx nax nya lax Lya naa laa",
            "xxx axx yax yya aax asa yaa aaa",
        ]
        for (from, row) in expected.enumerated() {
            for (to, cell) in row.split(separator: " ").enumerated() {
                XCTAssertEqual(calculatePaneMotion(values[from], values[to], order), cell.map { names[$0]! }, "from \(from) to \(to)")
            }
        }
    }

    private func navigator(_ partitions: Int, _ history: [(Role, Int?)], aware: Bool = true) -> ThreePaneScaffoldNavigator<Int> {
        ThreePaneScaffoldNavigator(initialDestinationHistory: history.map { .init(pane: $0.0, contentKey: $0.1) },
                                   initialScaffoldDirective: calculatePaneScaffoldDirective(info(partitions == 1 ? 0 : 840, 480)),
                                   initialAdaptStrategies: ListDetailPaneScaffoldDefaults.adaptStrategies(),
                                   initialIsDestinationHistoryAware: aware)
    }
    private let list = ListDetailPaneScaffoldRole.List, detail = ListDetailPaneScaffoldRole.Detail, extra = ListDetailPaneScaffoldRole.Extra

    @MainActor func testSinglePaneNavigateAndBack() async {
        let n = navigator(1, [(list, nil)])
        XCTAssertFalse(n.canNavigateBack())
        await n.navigateTo(detail, contentKey: 0)
        XCTAssertEqual(n.scaffoldValue[detail], .Expanded)
        XCTAssertEqual(n.currentDestination?.contentKey, 0)
        #if !os(Linux)
        // As in Compose, a state that no page shows moves nowhere on Android and Linux.
        XCTAssertEqual(n.scaffoldState.currentState, n.scaffoldValue)
        #endif
        XCTAssertTrue(n.canNavigateBack())
        XCTAssertEqual(n.peekPreviousScaffoldValue()[list], .Expanded)
        let went = await n.navigateBack()
        XCTAssertTrue(went)
        XCTAssertEqual(n.scaffoldValue[detail], .Hidden)
        XCTAssertEqual(n.currentDestination?.pane, list)
        XCTAssertNil(n.currentDestination?.contentKey)
        XCTAssertFalse(n.canNavigateBack())
    }

    @MainActor func testBackBehaviors() async {
        XCTAssertFalse(navigator(2, [(list, nil), (detail, 0)]).canNavigateBack())      // nothing would change

        let pop = navigator(2, [(list, nil), (detail, 0)])
        XCTAssertTrue(pop.canNavigateBack(.PopLatest))
        await pop.navigateBack(.PopLatest)
        XCTAssertEqual(pop.currentDestination?.pane, list)

        let destination = navigator(2, [(list, nil), (detail, 0), (detail, 1)])
        XCTAssertTrue(destination.canNavigateBack(.PopUntilCurrentDestinationChange))
        await destination.navigateBack(.PopUntilCurrentDestinationChange)
        XCTAssertEqual(destination.currentDestination?.pane, list)
        XCTAssertFalse(navigator(2, [(detail, 0), (detail, 1)]).canNavigateBack(.PopUntilCurrentDestinationChange))

        let content = navigator(2, [(list, nil), (detail, 0), (detail, 1)])
        await content.navigateBack(.PopUntilContentChange)
        XCTAssertEqual(content.currentDestination?.contentKey, 0)
        XCTAssertEqual(content.currentDestination?.pane, detail)

        let onlyShape = navigator(2, [(list, 0), (detail, 0), (extra, 0)])
        await onlyShape.navigateBack(.PopUntilContentChange)
        XCTAssertEqual(onlyShape.currentDestination?.pane, detail)
        XCTAssertFalse(navigator(2, [(list, 0), (detail, 0)]).canNavigateBack(.PopUntilContentChange))
    }

    @MainActor func testSupportingPaneBack() async {
        let main = SupportingPaneScaffoldRole.Main, supporting = SupportingPaneScaffoldRole.Supporting
        let n = ThreePaneScaffoldNavigator<Int>(initialDestinationHistory: [.init(pane: main)],
                                                initialScaffoldDirective: calculatePaneScaffoldDirective(info(0, 480)),
                                                initialAdaptStrategies: SupportingPaneScaffoldDefaults.adaptStrategies())
        await n.navigateTo(supporting)
        XCTAssertEqual([n.scaffoldValue[main], n.scaffoldValue[supporting]], [.Hidden, .Expanded])
        let went = await n.navigateBack()
        XCTAssertTrue(went)
        XCTAssertEqual([n.scaffoldValue[main], n.scaffoldValue[supporting]], [.Expanded, .Hidden])
        XCTAssertFalse(n.canNavigateBack())
    }

    func testHistoryAwareness() {
        XCTAssertEqual(shown(navigator(2, [(list, nil), (detail, 0), (extra, 0)]).scaffoldValue), "P-T")
        XCTAssertEqual(shown(navigator(2, [(list, nil), (detail, 0), (extra, 0)], aware: false).scaffoldValue), "P-T")
        XCTAssertEqual(shown(navigator(2, [(list, nil), (extra, 0)]).scaffoldValue), "-ST")
        XCTAssertEqual(shown(navigator(2, [(list, nil), (extra, 0)], aware: false).scaffoldValue), "P-T")
    }

    func testExpansionAnchors() {
        XCTAssertEqual(PaneExpansionAnchor.Proportion(0.5).positionIn(1000, .ltr), 500)
        XCTAssertEqual(PaneExpansionAnchor.Offset.fromStart(200).positionIn(1000, .ltr), 200)
        XCTAssertEqual(PaneExpansionAnchor.Offset.fromEnd(200).positionIn(1000, .ltr), 800)
        XCTAssertEqual(PaneExpansionAnchor.Offset.fromStart(200).positionIn(1000, .rtl), 800)
    }

    /// A phone turned sideways is wide but low: the height class says it is no tablet, and the bar stays a bar.
    func testPhoneInLandscape() {
        let upright = window(412, 915), sideways = window(915, 412)
        XCTAssertEqual([upright.windowSizeClass.minWidthDp, upright.windowSizeClass.minHeightDp], [0, 900])
        XCTAssertEqual([sideways.windowSizeClass.minWidthDp, sideways.windowSizeClass.minHeightDp], [840, 0])
        XCTAssertEqual(NavigationSuiteScaffoldDefaults.navigationSuiteType(sideways), .ShortNavigationBarMedium)
        XCTAssertEqual(NavigationSuiteScaffoldDefaults.calculateFromAdaptiveInfo(sideways), .NavigationBar)
        // As Google's directive: the width alone counts the panes side by side, and a low window stacks none.
        let d = calculatePaneScaffoldDirective(sideways)
        XCTAssertEqual([d.maxHorizontalPartitions, d.maxVerticalPartitions], [2, 1])
        XCTAssertEqual(calculatePaneScaffoldDirective(window(800, 360)).maxHorizontalPartitions, 1)
    }

    func testFoldFolded() {
        let i = window(411, 797)
        let d = calculatePaneScaffoldDirective(i)
        XCTAssertEqual([d.maxHorizontalPartitions, d.maxVerticalPartitions], [1, 1])
        XCTAssertEqual(NavigationSuiteScaffoldDefaults.navigationSuiteType(i), .ShortNavigationBarCompact)
    }

    /// Flat open, the fold splits nothing.
    func testFoldUnfolded() {
        let i = window(841, 701, [fold(.vertical, .flat)])
        XCTAssertFalse(i.windowPosture.isTabletop)
        let d = calculatePaneScaffoldDirective(i)
        XCTAssertEqual([d.maxHorizontalPartitions, d.maxVerticalPartitions, d.excludedBounds.count], [2, 1, 0])
        XCTAssertEqual(NavigationSuiteScaffoldDefaults.navigationSuiteType(i), .WideNavigationRailCollapsed)
    }

    /// Half open like a book: two panes, one on each side of the fold.
    func testFoldHalfOpenAsABook() {
        let i = window(841, 701, [fold(.vertical, .halfOpened)])
        XCTAssertFalse(i.windowPosture.isTabletop)
        let d = calculatePaneScaffoldDirective(i)
        XCTAssertEqual([d.maxHorizontalPartitions, d.maxVerticalPartitions, d.excludedBounds.count], [2, 1, 1])
    }

    func testFoldTabletop() {
        let i = window(701, 841, [fold(.horizontal, .halfOpened)])
        XCTAssertTrue(i.windowPosture.isTabletop)
        let d = calculatePaneScaffoldDirective(i)
        XCTAssertEqual([d.maxHorizontalPartitions, d.maxVerticalPartitions], [1, 2])
        XCTAssertEqual(NavigationSuiteScaffoldDefaults.navigationSuiteType(i), .ShortNavigationBarMedium)
        XCTAssertEqual(NavigationSuiteScaffoldDefaults.calculateFromAdaptiveInfo(i), .NavigationBar)
    }

    func testNavigationSuiteType() {
        func type(_ w: Int, _ h: Int) -> NavigationSuiteType { NavigationSuiteScaffoldDefaults.navigationSuiteType(info(w, h)) }
        XCTAssertEqual(type(0, 900), .ShortNavigationBarCompact)
        XCTAssertEqual(type(600, 0), .ShortNavigationBarMedium)
        XCTAssertEqual(type(600, 480), .WideNavigationRailCollapsed)
        XCTAssertEqual(NavigationSuiteScaffoldDefaults.calculateFromAdaptiveInfo(info(0, 900)), .NavigationBar)
        XCTAssertEqual(NavigationSuiteScaffoldDefaults.calculateFromAdaptiveInfo(info(840, 480)), .NavigationRail)
    }

    /// Every pair of a width and a height class, held as tabletop or not.
    func testNavigationSuiteTypeForEachSizeClass() {
        for width in [0, 600, 840, 1200, 1600] {
            for height in [0, 480, 900] {
                for tabletop in [false, true] {
                    let i = info(width, height, Posture(isTabletop: tabletop))
                    let low = tabletop || height == 0
                    let type: NavigationSuiteType = width == 0 ? .ShortNavigationBarCompact
                        : low ? .ShortNavigationBarMedium : .WideNavigationRailCollapsed
                    XCTAssertEqual(NavigationSuiteScaffoldDefaults.navigationSuiteType(i), type, "\(width)x\(height) \(tabletop)")
                    XCTAssertEqual(NavigationSuiteScaffoldDefaults.calculateFromAdaptiveInfo(i),
                                   width == 0 || low ? .NavigationBar : .NavigationRail, "\(width)x\(height) \(tabletop)")
                }
            }
        }
    }
}

/// Where an element ended up, in dp.
private final class Frame {
    var x = 0.0, y = 0.0, w = 0.0, h = 0.0
    var modifier: Modifier {
        Modifier.empty.fillMaxSize().onGloballyPositioned { [self] c in
            x = Double(c.boundsInRoot.minX); y = Double(c.boundsInRoot.minY); w = Double(c.boundsInRoot.width); h = Double(c.boundsInRoot.height)
        }
    }
    var list: [Double] { [x, y, w, h] }
}

final class AdaptiveLayoutTests: XCTestCase {
    private func host(width: Double, height: Double = 800, _ content: @escaping () -> Void, _ body: @MainActor (HeadlessHost) -> Void) {
        MainActor.assumeIsolated {
            let h = HeadlessHost(width: width, height: height, density: 1, content: content)
            h.settle()
            body(h)
            h.close()
        }
    }

    private func listDetail(_ list: Frame, _ detail: Frame, _ extra: Frame) -> () -> Void {
        {
            let navigator = rememberListDetailPaneScaffoldNavigator(Int.self)
            NavigableListDetailPaneScaffold(
                navigator: navigator,
                listPane: { pane in pane.AnimatedPane { _ in Box(list.modifier) {} } },
                detailPane: { pane in pane.AnimatedPane { _ in Box(detail.modifier) {} } },
                extraPane: { pane in pane.AnimatedPane { _ in Box(extra.modifier) {} } })
        }
    }

    func testOnePaneOnACompactWindow() {
        let list = Frame(), detail = Frame(), extra = Frame()
        host(width: 400, listDetail(list, detail, extra)) { _ in
            XCTAssertEqual(list.list, [0, 0, 400, 800])
            XCTAssertEqual(detail.w, 0)
        }
    }

    func testTwoPanesOnAnExpandedWindow() {
        let list = Frame(), detail = Frame(), extra = Frame()
        host(width: 900, listDetail(list, detail, extra)) { _ in
            XCTAssertEqual(list.list, [0, 0, 360, 800])
            XCTAssertEqual(detail.list, [384, 0, 516, 800])
            XCTAssertEqual(extra.w, 0)
        }
    }

    /// Read from the right the list is the right pane.
    func testTwoPanesReadFromTheRight() {
        let list = Frame(), detail = Frame(), extra = Frame()
        let page = listDetail(list, detail, extra)
        host(width: 900, { CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) { page() } }) { _ in
            XCTAssertEqual(list.list, [540, 0, 360, 800])
            XCTAssertEqual(detail.list, [0, 0, 516, 800])
        }
    }

    func testThreePanesOnAnExtraLargeWindow() {
        let list = Frame(), detail = Frame(), extra = Frame()
        host(width: 1700, height: 1000, listDetail(list, detail, extra)) { _ in
            XCTAssertEqual(list.list, [0, 0, 412, 1000])
            XCTAssertEqual(detail.list, [436, 0, 828, 1000])
            XCTAssertEqual(extra.list, [1288, 0, 412, 1000])
        }
    }

    func testSupportingPaneGoesUnderOnATallNarrowWindow() {
        let main = Frame(), supporting = Frame()
        host(width: 500, height: 1000, {
            let navigator = rememberSupportingPaneScaffoldNavigator(Int.self)
            NavigableSupportingPaneScaffold(
                navigator: navigator,
                mainPane: { pane in pane.AnimatedPane { _ in Box(main.modifier) {} } },
                supportingPane: { pane in pane.AnimatedPane { _ in Box(supporting.modifier) {} } })
        }) { _ in
            XCTAssertEqual(main.list, [0, 0, 500, 556])
            XCTAssertEqual(supporting.list, [0, 580, 500, 420])
        }
    }

    func testTapOpensTheDetailAndBackReturns() {
        let list = Frame(), detail = Frame()
        host(width: 400, {
            let navigator = rememberListDetailPaneScaffoldNavigator(Int.self)
            let scope = rememberCoroutineScope()
            NavigableListDetailPaneScaffold(
                navigator: navigator,
                listPane: { pane in pane.AnimatedPane { _ in
                    Box(list.modifier.then(Modifier.empty.clickable {
                        _ = scope.launch { await navigator.navigateTo(ListDetailPaneScaffoldRole.Detail, contentKey: 7) }
                    })) { SwiftMultiplatformMaterial3.Text("the list") }
                } },
                detailPane: { pane in pane.AnimatedPane { _ in Box(detail.modifier) { SwiftMultiplatformMaterial3.Text("the detail") } } })
        }) { h in
            XCTAssertTrue(h.shows("the list")); XCTAssertFalse(h.shows("the detail"))
            h.tap(200, 400)
            XCTAssertTrue(h.shows("the detail")); XCTAssertFalse(h.shows("the list"))
            XCTAssertEqual(detail.list, [0, 0, 400, 800])
            XCTAssertTrue(h.back())
            XCTAssertTrue(h.shows("the list")); XCTAssertFalse(h.shows("the detail"))
            XCTAssertEqual(list.list, [0, 0, 400, 800])
        }
    }

    /// A separating hinge the window reports splits the panes: one on each side of it.
    func testPanesStayOffASeparatingHinge() {
        let list = Frame(), detail = Frame(), extra = Frame()
        host(width: 900, listDetail(list, detail, extra)) { h in
            XCTAssertEqual(list.w, 360)
            var window = AndroidWindow(width: 900, height: 800, density: 1, fontScale: 1)
            window.foldingFeatures = [FoldingFeature(bounds: Rect(x: 440, y: 0, width: 20, height: 800), orientation: .vertical,
                                                     isSeparating: true)]
            h.view.update(window)
            h.settle()
            XCTAssertEqual(list.list, [0, 0, 440, 800])
            XCTAssertEqual(detail.list, [464, 0, 436, 800])
        }
    }

    /// A narrow window folded to tabletop gets room for a second pane under the first.
    func testTabletopPutsTheSupportingPaneUnder() {
        let main = Frame(), supporting = Frame()
        host(width: 500, height: 600, {
            let navigator = rememberSupportingPaneScaffoldNavigator(Int.self)
            NavigableSupportingPaneScaffold(
                navigator: navigator,
                mainPane: { pane in pane.AnimatedPane { _ in Box(main.modifier) {} } },
                supportingPane: { pane in pane.AnimatedPane { _ in Box(supporting.modifier) {} } })
        }) { h in
            XCTAssertEqual(main.list, [0, 0, 500, 600])
            XCTAssertEqual(supporting.w, 0)
            var window = AndroidWindow(width: 500, height: 600, density: 1, fontScale: 1)
            window.foldingFeatures = [FoldingFeature(bounds: Rect(x: 0, y: 300, width: 500, height: 0), orientation: .horizontal,
                                                     state: .halfOpened, isSeparating: true)]
            h.view.update(window)
            h.settle()
            XCTAssertEqual(main.list, [0, 0, 500, 288])
            XCTAssertEqual(supporting.list, [0, 312, 500, 288])
        }
    }

    /// The open detail stays open through a resize: beside the list when wide, alone when narrow, and back then returns.
    func testOpenDetailFollowsAResizedWindow() {
        let list = Frame(), detail = Frame()
        host(width: 400, {
            let navigator = rememberListDetailPaneScaffoldNavigator(Int.self)
            let scope = rememberCoroutineScope()
            NavigableListDetailPaneScaffold(
                navigator: navigator,
                listPane: { pane in pane.AnimatedPane { _ in
                    Box(list.modifier.then(Modifier.empty.clickable {
                        _ = scope.launch { await navigator.navigateTo(ListDetailPaneScaffoldRole.Detail, contentKey: 7) }
                    })) { SwiftMultiplatformMaterial3.Text("the list") }
                } },
                detailPane: { pane in pane.AnimatedPane { _ in Box(detail.modifier) { SwiftMultiplatformMaterial3.Text("the detail") } } })
        }) { h in
            h.tap(200, 400)
            XCTAssertTrue(h.shows("the detail")); XCTAssertFalse(h.shows("the list"))

            h.view.update(AndroidWindow(width: 900, height: 800, density: 1, fontScale: 1))
            h.settle()
            XCTAssertTrue(h.shows("the list")); XCTAssertTrue(h.shows("the detail"))
            XCTAssertEqual(list.list, [0, 0, 360, 800])
            XCTAssertEqual(detail.list, [384, 0, 516, 800])
            XCTAssertFalse(h.back())        // both panes show already: nothing to go back to

            h.view.update(AndroidWindow(width: 400, height: 800, density: 1, fontScale: 1))
            h.settle()
            XCTAssertTrue(h.shows("the detail")); XCTAssertFalse(h.shows("the list"))
            XCTAssertTrue(h.back())
            XCTAssertTrue(h.shows("the list")); XCTAssertFalse(h.shows("the detail"))
        }
    }

    func testDragHandleMovesTheSplit() {
        let list = Frame(), detail = Frame()
        host(width: 900, {
            let navigator = rememberListDetailPaneScaffoldNavigator(Int.self)
            NavigableListDetailPaneScaffold(
                navigator: navigator,
                listPane: { pane in pane.AnimatedPane { _ in Box(list.modifier) {} } },
                detailPane: { pane in pane.AnimatedPane { _ in Box(detail.modifier) {} } },
                paneExpansionDragHandle: { _, state in
                    let source = remember { MutableInteractionSource() }
                    Box(Modifier.empty.size(24, 80).paneExpansionDraggable(state, minTouchTargetSize: 48, interactionSource: source)) {}
                })
        }) { h in
            XCTAssertEqual(list.w, 360)
            h.drag(from: (372, 400), to: (500, 400))
            XCTAssertGreaterThan(list.w, 450)
            XCTAssertEqual(list.w + 24 + detail.w, 900, accuracy: 1)
        }
    }

    /// A window that is resized tells its size as LinuxWindow does on SDL's events, and the bar turns into a rail and back.
    func testNavigationSuiteFollowsTheWindow() {
        let body = Frame(), widthClass = Ref(-1)
        host(width: 400, {
            MaterialTheme {
                NavigationSuiteScaffold(navigationItems: {
                    NavigationSuiteItem(selected: true, onClick: {}, icon: {}, label: { SwiftMultiplatformMaterial3.Text("Home") })
                }) {
                    widthClass.value = currentWindowAdaptiveInfoV2().windowSizeClass.minWidthDp
                    Box(body.modifier) {}
                }
            }
        }) { h in
            for (width, expected) in [(400.0, 0), (900.0, 840), (400.0, 0)] {
                h.view.update(AndroidWindow(width: width, height: 800, density: 1, fontScale: 1))
                h.settle()
                XCTAssertEqual(widthClass.value, expected)
                if expected == 0 { XCTAssertEqual(body.w, width); XCTAssertEqual(body.x, 0); XCTAssertLessThan(body.h, 800) }
                else { XCTAssertGreaterThan(body.x, 0); XCTAssertEqual(body.w, width - body.x); XCTAssertEqual(body.h, 800) }
            }
        }
    }

    func testNavigationSuiteTakesABarOrARail() {
        for (width, bar) in [(400.0, true), (900.0, false)] {
            let body = Frame()
            host(width: width, {
                MaterialTheme {
                    NavigationSuiteScaffold(navigationItems: {
                        NavigationSuiteItem(selected: true, onClick: {}, icon: {}, label: { SwiftMultiplatformMaterial3.Text("Home") })
                    }) { Box(body.modifier) {} }
                }
            }) { h in
                XCTAssertTrue(h.shows("Home"))
                if bar { XCTAssertEqual(body.w, width); XCTAssertLessThan(body.h, 800) }
                else { XCTAssertGreaterThan(body.x, 0); XCTAssertEqual(body.h, 800) }
            }
        }
    }
}
#endif
