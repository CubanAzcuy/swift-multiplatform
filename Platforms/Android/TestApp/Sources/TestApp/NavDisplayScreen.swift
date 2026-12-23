import ComposeFoundation
import ComposeNavigation
import ComposeNavigationUI
import MetalCompose
import MetalComposeRuntime

private enum DemoRoute: NavKey {
    case list
    case detail(Int)
    case nested(Int)
    case picker
}

private let colours = ["Red", "Green", "Blue"]

/// Navigation 3: list, detail, nested detail, a dialog that hands a result back, and a counter of each entry's own.
/// The back gesture previews the screen under it; on a wide screen the list and the detail are side by side.
@Composable
func NavDisplayScreen() {
    let stack = rememberNavBackStack(DemoRoute.list)
    let results = rememberNavResultStore()
    let decorators: [any NavEntryDecorator] = [rememberSaveableStateHolderNavEntryDecorator(),
                                               rememberViewModelStoreNavEntryDecorator(),
                                               ResultStoreNavEntryDecorator(store: results)]
    Column(Modifier.empty.fillMaxSize()) {
        MetalCompose.Text("Stack: \(stack.count)", modifier: Modifier.empty.padding(horizontal: pagePadding, vertical: 4))
        NavDisplay(backStack: stack, modifier: Modifier.empty.fillMaxWidth().weight(1), entryDecorators: decorators,
                   sceneStrategies: [DialogSceneStrategy(), SplitViewSceneStrategy(), SinglePaneSceneStrategy()]) { key in
            switch key.as(DemoRoute.self)! {
            case .list: return NavEntry(key: key, metadata: [NavMetadata.paneRole: PaneRole.list]) { DemoList(stack) }
            case .detail(let item): return NavEntry(key: key, metadata: [NavMetadata.paneRole: PaneRole.detail]) { DemoDetail(stack, item, key.contentKey) }
            case .nested(let item): return NavEntry(key: key, metadata: slide) { DemoNested(stack, item) }
            case .picker: return NavEntry(key: key, metadata: DialogSceneStrategy.dialog()) { DemoPicker(stack) }
            }
        }
    }
}

/// The nested screen slides in from the side, and out again.
private let slide: [String: Any] = NavMetadata.transitionSpec { scope in
    scope.slideIntoContainer(towards: .start).togetherWith(fadeOut())
}.merging(NavMetadata.popTransitionSpec { scope in
    fadeIn().togetherWith(scope.slideOutOfContainer(towards: .end))
}) { a, _ in a }

@Composable
private func DemoPage(_ title: String, _ content: @escaping () -> Void) {
    Surface(Modifier.empty.fillMaxSize(), color: MaterialThemeValues.colorScheme.surfaceContainer) {
        let count = rememberSaveable { mutableStateOf(0) }
        Column(Modifier.empty.padding(pagePadding), spacing: 12) {
            MetalCompose.Text(title)
            MetalCompose.OutlinedButton(onClick: { count.value += 1 }) { MetalCompose.Text("Counted \(count.value)") }
            content()
        }
    }
}

@Composable
private func DemoList(_ stack: NavBackStack) {
    DemoPage("List") {
        for item in 1...5 {
            key(item) {
                MetalCompose.Button(onClick: { stack.popUpTo(DemoRoute.list); stack.push(DemoRoute.detail(item)) }) { MetalCompose.Text("Item \(item)") }
            }
        }
    }
}

@Composable
private func DemoDetail(_ stack: NavBackStack, _ item: Int, _ contentKey: String) {
    let picked = LocalNavResultStore.current?.getResult(for: NavResultKey<String>("\(contentKey)/pick"))
    DemoPage("Item \(item)") {
        MetalCompose.Text("Colour: \(picked ?? "none")")
        MetalCompose.Button(onClick: { stack.push(DemoRoute.picker) }) { MetalCompose.Text("Choose a colour") }
        MetalCompose.Button(onClick: { stack.push(DemoRoute.nested(item)) }) { MetalCompose.Text("Go deeper") }
    }
}

@Composable
private func DemoNested(_ stack: NavBackStack, _ item: Int) {
    DemoPage("Inside item \(item)") {
        MetalCompose.Button(onClick: { stack.pop() }) { MetalCompose.Text("Back") }
    }
}

@Composable
private func DemoPicker(_ stack: NavBackStack) {
    let results = LocalNavResultStore.current
    Surface(shape: RoundedCornerShape(28), color: MaterialThemeValues.colorScheme.surfaceContainerHigh) {
        Column(Modifier.empty.padding(24), spacing: 8) {
            MetalCompose.Text("Choose a colour")
            for colour in colours {
                key(colour) {
                    MetalCompose.TextButton(onClick: {
                        // The entry under the dialog asked, so the result is stored under its content key.
                        if stack.count >= 2 { results?.setResult(colour, for: NavResultKey<String>("\(stack.keys[stack.count - 2].contentKey)/pick")) }
                        stack.pop()
                    }) { MetalCompose.Text(colour) }
                }
            }
        }
    }
}
