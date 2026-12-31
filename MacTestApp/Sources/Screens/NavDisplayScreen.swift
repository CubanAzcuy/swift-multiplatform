import SwiftMultiplatformNavigation
import SwiftMultiplatformNavigationUI
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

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
        Text("Stack: \(stack.count)", modifier: Modifier.empty.padding(horizontal: pagePadding, vertical: 4))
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
    Box(Modifier.empty.fillMaxSize().background(LocalColorScheme.current.background)) {
        let count = rememberSaveable { mutableStateOf(0) }
        Column(Modifier.empty.padding(pagePadding), spacing: 12) {
            Text(title)
            Button("Counted \(count.value)") { count.value += 1 }
            content()
        }
    }
}

@Composable
private func DemoList(_ stack: NavBackStack) {
    DemoPage("List") {
        for item in 1...5 {
            key(item) {
                Button("Item \(item)") { stack.popUpTo(DemoRoute.list); stack.push(DemoRoute.detail(item)) }
            }
        }
    }
}

@Composable
private func DemoDetail(_ stack: NavBackStack, _ item: Int, _ contentKey: String) {
    let picked = LocalNavResultStore.current?.getResult(for: NavResultKey<String>("\(contentKey)/pick"))
    DemoPage("Item \(item)") {
        Text("Colour: \(picked ?? "none")")
        Button("Choose a colour") { stack.push(DemoRoute.picker) }
        Button("Go deeper") { stack.push(DemoRoute.nested(item)) }
    }
}

@Composable
private func DemoNested(_ stack: NavBackStack, _ item: Int) {
    DemoPage("Inside item \(item)") {
        Button("Back") { _ = stack.pop() }
    }
}

@Composable
private func DemoPicker(_ stack: NavBackStack) {
    let results = LocalNavResultStore.current
    Box(Modifier.empty.background(LocalColorScheme.current.background, shape: .rounded(28))) {
        Column(Modifier.empty.padding(24), spacing: 8) {
            Text("Choose a colour")
            for colour in colours {
                key(colour) {
                    Button(colour) {
                        // The entry under the dialog asked, so the result is stored under its content key.
                        if stack.count >= 2 { results?.setResult(colour, for: NavResultKey<String>("\(stack.keys[stack.count - 2].contentKey)/pick")) }
                        stack.pop()
                    }
                }
            }
        }
    }
}
