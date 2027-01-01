import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

private let sections = ["Mail", "Window"]

/// The navigation suite around a list-detail scaffold, and what the window reports. Rotate, split the screen or
/// fold the device: the bar turns into a rail and the panes come and go. Back goes from detail to list.
@Composable
func AdaptiveScreen() {
    let section = remember { mutableStateOf(0) }
    NavigationSuiteScaffold(navigationItems: {
        for i in 0..<sections.count {
            key(i) {
                NavigationSuiteItem(selected: section.value == i, onClick: { section.value = i },
                                    icon: { Icon(imageVector: LabIcons.home, contentDescription: nil) },
                                    label: { SwiftMultiplatformMaterial3.Text(sections[i]) })
            }
        }
    }) {
        if section.value == 0 { AdaptiveMail() } else { AdaptiveWindow() }
    }
}

@Composable
private func AdaptiveWindow() {
    let info = currentWindowAdaptiveInfoV2()
    let size = currentWindowDpSize()
    let directive = calculatePaneScaffoldDirective(info)
    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(16), spacing: 8) {
        SwiftMultiplatformMaterial3.Text("Window \(Int(size.width)) x \(Int(size.height)) dp")
        SwiftMultiplatformMaterial3.Text("Size class: width at least \(info.windowSizeClass.minWidthDp), height at least \(info.windowSizeClass.minHeightDp)")
        SwiftMultiplatformMaterial3.Text("Tabletop: \(info.windowPosture.isTabletop ? "yes" : "no")")
        SwiftMultiplatformMaterial3.Text("Folds: \(info.windowPosture.hingeList.count)")
        for i in 0..<info.windowPosture.hingeList.count {
            let hinge = info.windowPosture.hingeList[i]
            key(i) {
                SwiftMultiplatformMaterial3.Text("\(hinge.isVertical ? "Vertical" : "Horizontal") at \(Int(hinge.bounds.minX)), \(Int(hinge.bounds.minY)): "
                    + "\(hinge.isFlat ? "flat" : "half open")\(hinge.isSeparating ? ", separating" : "")\(hinge.isOccluding ? ", hides content" : "")")
            }
        }
        SwiftMultiplatformMaterial3.Text("Panes side by side: \(directive.maxHorizontalPartitions), stacked: \(directive.maxVerticalPartitions)")
    }
}

@Composable
private func AdaptiveMail() {
    let navigator = rememberListDetailPaneScaffoldNavigator(Int.self)
    let scope = rememberCoroutineScope()
    NavigableListDetailPaneScaffold(
        navigator: navigator,
        listPane: { pane in
            pane.AnimatedPane { _ in
                LazyColumn(Modifier.empty.fillMaxSize()) { list in
                    list.items(count: 30) { i in
                        ListItem(onClick: { _ = scope.launch { await navigator.navigateTo(ListDetailPaneScaffoldRole.Detail, contentKey: i) } }) {
                            SwiftMultiplatformMaterial3.Text("Message \(i)")
                        }
                    }
                }
            }
        },
        detailPane: { pane in
            pane.AnimatedPane { _ in
                Surface(Modifier.empty.fillMaxSize(), color: MaterialThemeValues.colorScheme.surfaceContainer) {
                    Column(Modifier.empty.fillMaxSize().padding(24), spacing: 12) {
                        if let message = navigator.currentDestination?.contentKey {
                            SwiftMultiplatformMaterial3.Text("Message \(message)")
                            SwiftMultiplatformMaterial3.Button(onClick: {
                                _ = scope.launch { await navigator.navigateTo(ListDetailPaneScaffoldRole.Extra, contentKey: message) }
                            }) { SwiftMultiplatformMaterial3.Text("About it") }
                        } else {
                            SwiftMultiplatformMaterial3.Text("Pick a message")
                        }
                    }
                }
            }
        },
        extraPane: { pane in
            pane.AnimatedPane { _ in
                Column(Modifier.empty.fillMaxSize().padding(24)) { SwiftMultiplatformMaterial3.Text("The third pane") }
            }
        },
        paneExpansionDragHandle: { _, state in
            let source = remember { MutableInteractionSource() }
            VerticalDragHandle(Modifier.empty.paneExpansionDraggable(state, minTouchTargetSize: LocalMinimumInteractiveComponentSize.current,
                                                                     interactionSource: source),
                               interactionSource: source)
        })
}
