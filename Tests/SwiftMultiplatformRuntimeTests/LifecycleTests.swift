import XCTest
@testable import SwiftMultiplatformRuntime

/// lifecycle-runtime-compose (child lifecycles) and lifecycle-viewmodel-compose.
final class LifecycleViewModelTests: XCTestCase {
    final class CounterViewModel: ViewModel {
        static var cleared = 0
        var count = 0
        var closed = false
        override init() {
            super.init()
            addCloseable { [unowned self] in self.closed = true }
        }
        override func onCleared() { CounterViewModel.cleared += 1 }
    }

    func testViewModelIsSharedInOwnerAndClearedWithIt() {
        CounterViewModel.cleared = 0
        let root = TNode("root")
        let recomposer = Recomposer()
        let c = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
        let owner = SimpleViewModelStoreOwner()
        let tick = mutableStateOf(0)
        var seen: [ObjectIdentifier] = []
        c.setContent {
            CompositionLocalProvider(LocalViewModelStoreOwner.provides(owner)) {
                _ = tick.value
                let a = viewModel { CounterViewModel() }
                let b = viewModel { CounterViewModel() }     // same type, same owner → same instance
                XCTAssertTrue(a === b)
                seen.append(ObjectIdentifier(a))
            }
        }
        tick.value = 1
        Snapshot.sendApplyNotifications()
        recomposer.performRecompose()
        XCTAssertEqual(seen.count, 2, "it recomposed")
        XCTAssertEqual(Set(seen).count, 1, "survives recomposition")
        let vm = owner.viewModelStore.get(owner.viewModelStore.keys.first!) as! CounterViewModel
        c.dispose()
        XCTAssertEqual(CounterViewModel.cleared, 0, "the owner, not the composition, scopes it")
        owner.viewModelStore.clear()
        XCTAssertEqual(CounterViewModel.cleared, 1)
        XCTAssertTrue(vm.closed)
        XCTAssertTrue(vm.isCleared)
    }

    func testScopedOwnerClearsWhenEntryLeaves() {
        CounterViewModel.cleared = 0
        let root = TNode("root")
        let recomposer = Recomposer()
        let c = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
        let show = mutableStateOf(true)
        c.setContent {
            if show.value {
                let entryOwner = rememberViewModelStoreOwner()
                CompositionLocalProvider(LocalViewModelStoreOwner.provides(entryOwner)) {
                    _ = viewModel { CounterViewModel() }
                }
            }
        }
        XCTAssertEqual(CounterViewModel.cleared, 0)
        show.value = false
        Snapshot.sendApplyNotifications()
        recomposer.performRecompose()
        XCTAssertEqual(CounterViewModel.cleared, 1, "popping the entry clears its ViewModels")
        c.dispose()
    }

    func testChildLifecycleIsCappedAndDestroyedOnLeave() {
        let root = TNode("root")
        let recomposer = Recomposer()
        let c = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
        let host = Lifecycle(initial: .initialized)
        host.moveTo(.resumed)
        let top = mutableStateOf(true)
        let show = mutableStateOf(true)
        var child: Lifecycle?
        var events: [Lifecycle.Event] = []
        var token: LifecycleObservation?
        c.setContent {
            CompositionLocalProvider(LocalLifecycle.provides(host)) {
                if show.value {
                    LifecycleOwnerScope(maxLifecycle: top.value ? .resumed : .created) {
                        child = LocalLifecycle.current
                        _ = LocalLifecycleOwner.current
                    }
                }
            }
        }
        token = child!.addObserver { events.append($0) }
        XCTAssertEqual(child?.currentStateUntracked, .resumed)

        top.value = false                       // another entry was pushed on top
        Snapshot.sendApplyNotifications()
        recomposer.performRecompose()
        XCTAssertEqual(child?.currentStateUntracked, .created)

        host.moveTo(.created)                   // app went to background: child stays ≤ parent
        top.value = true
        Snapshot.sendApplyNotifications()
        recomposer.performRecompose()
        XCTAssertEqual(child?.currentStateUntracked, .created)
        host.moveTo(.resumed)
        XCTAssertEqual(child?.currentStateUntracked, .resumed)

        show.value = false                      // entry popped
        Snapshot.sendApplyNotifications()
        recomposer.performRecompose()
        XCTAssertEqual(child?.currentStateUntracked, .destroyed)
        XCTAssertEqual(events, [.onCreate, .onStart, .onResume, .onPause, .onStop, .onStart, .onResume,
                                .onPause, .onStop, .onDestroy])
        token = nil
        _ = token
        c.dispose()
    }
}
