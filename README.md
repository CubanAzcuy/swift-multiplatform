# MetalCompose

A Swift port of the Jetpack Compose runtime model for iOS: a real slot table, composer, recomposer,
strong skipping and lazy-list node reuse. It renders into one `UIView` / one `CAMetalLayer`.

```swift
@Composable
func CounterCard(count: Int, onIncrement: @escaping () -> Void) {
    Row(Modifier.fillMaxWidth().background(.surface, cornerRadius: 14).padding(16)) {
        Text("Count: \(count)", modifier: Modifier.weight(1))
        Button("+1", onClick: onIncrement)
    }
}
```

**Status:** the drop the author compiled (internally v5, which they call "v2") builds, passes 39 tests and
survives stress runs on Mac Catalyst and the iOS Simulator; all of the author's fixes are folded in (see
`HANDOVER.md`). The v6 parity pass and the v7 runtime/compiler work below have **not been compiled yet**. All files parse (tree-sitter). Parity tracking: `PARITY.md` (by module)
and `PARITY_GAPS.md` (every API, with priorities). The ChangeList composer and gap buffer are modelled line for line in Python
(`Tools/AlgorithmCheck`: `python3 test_v2.py`, `python3 gap_array.py`) and pass randomized tests.
Expect some type-level compile fixes on the first `swift build` in Xcode 16+ (Swift 6.0+, iOS 17).

## Android

The same Swift code runs on Android, drawn by Android's own renderer. `Platforms/Android/compose-android new ~/MyApp` makes an app,
`compose-android run` puts it on a phone. See `docs/multiplatform/ANDROID_APP.md`.

## Layout (mirrors androidx/compose)

```
Sources/MetalComposeMacros/                 compose/compiler        (@Composable body macro)
Sources/MetalComposeRuntime/runtime/        compose/runtime/runtime
                            runtime-saveable/                   runtime-saveable
                            runtime-interop/                    (≈ runtime-livedata / -rxjava: Combine, Observation, KVO)
                            lifecycle-runtime-compose/          (androidx lifecycle)
                            molecule/                           (cashapp/molecule)
Sources/MetalCompose/ui/ui/                 compose/ui/ui           (Modifier, node/, platform/ = ComposeView + Metal)
                     ui/ui-graphics/                  ui-graphics
                     ui/ui-text/                      ui-text
                     ui/ui-unit/                      ui-unit
                     foundation/foundation/           compose/foundation/foundation (lazy/, scroll, Canvas, clickable)
                     foundation/foundation-layout/              foundation-layout (Box/Row/Column, padding, size)
                     animation/animation-core/        compose/animation/animation-core
                     cupertino/                       (≈ compose/material3, iOS design system)
```

`PARITY.md` tracks every androidx module and its public API as implemented, partial or missing.

## Call-site keys (why `withCallSite` appears in expanded code)

Compose's compiler gives every call its own group key. Here, composable APIs take
`file: #fileID, line: #line, column: #column` defaults, hashed by `siteKey`. One catch: inside a
macro-expanded `@Composable` body, Swift evaluates every such default at the location of the attached
function, so all calls in the body would share one key. That's what caused the crash when a reused
LazyColumn slot matched the wrong group.

So the macro wraps each statement (including statements inside nested closures and `if`/`for` blocks)
in `withCallSite(<its source position>) { ... }`, and `siteKey` mixes the current value in. A restart scope
captures the value when it first runs and replays it when it recomposes alone, so keys stay identical.
Statements that can't move into a closure (top-level `return`/`break`/`continue`/`fallthrough`, `try`,
`await`, or `$0` from an enclosing closure) are left as they are and share the enclosing site; their nested
blocks are still rewritten. Code outside `@Composable` (library functions, `Restartable { }` by hand) gets real
`#line`/`#column` values and needs nothing.

## Modules

| Module | What | Imports |
|---|---|---|
| `MetalComposeMacros` | `@Composable` body macro: the stand-in for the Kotlin compiler plugin | SwiftSyntax |
| `MetalComposeRuntime` | slot table, composer, composition, recomposer, snapshot state, effects, locals, animation | Foundation only |
| `MetalCompose` | modifiers, `LayoutNode` applier, components, `LazyColumn`, Metal renderer, `ComposeView` | UIKit, Metal |

Run the runtime and macro tests on a Mac: `swift test` (the UI module compiles to nothing off-iOS).

## How it maps to androidx.compose.runtime

| Compose | Here |
|---|---|
| `SlotTable` (groups + slots, anchors) | `SlotTable.swift`. Same layout: per-group key, object key, size, node count, own/total data size; a group's own slots precede its children's. Edits use plain arrays instead of Compose's gap buffers (see below). |
| `ComposerImpl.start/endGroup`, `Pending` key matching | `Composer.startGroup`: positional match, then search the remaining siblings by key (move), otherwise insert. `endGroup` removes unvisited siblings. |
| `startRestartGroup` / `$changed` / `skipToGroupEnd` / `updateScope` | `startRestartGroup`, `changed`, `canSkip`, `skipToGroupEnd` (still recomposes invalid scopes nested inside), `endRestartGroup(block:)` |
| Strong skipping | `areEqual`: `==` for Equatable, `===` for objects; lambdas become memoized `Callback`/`LambdaBox` with stable identity and always-latest `fn` |
| `ComposeNode` / `Applier` / change list | `startNode` plus recorded `insert/remove/move/update`, applied after composition |
| `RememberObserver`, `DisposableEffect`, `SideEffect`, `LaunchedEffect` | Same semantics; dispatched after apply (forgotten in reverse order, then remembered); abandoned observers get neither call |
| `key(...)`, movable groups | `key(id) { }` uses the object key; reorders produce node moves and keep remembered state |
| `ReusableComposition.deactivate` / `setContentWithReuse` | Same: deactivate forgets remembered values and keeps table and nodes; reuse recomputes `remember` and disables skipping |
| `compositionLocalOf` / `staticCompositionLocalOf` | dynamic locals are state boxes (only readers recompose); static ones disable skipping in the subtree on change |
| Snapshot state, `derivedStateOf`, `mutableStateListOf` | `SnapshotCore.swift` (MVCC engine) + `Snapshot.swift` (state types): isolated snapshots, merge on apply, derived validity by dependency record tokens |
| `Recomposer`, `BroadcastFrameClock` | `Recomposer` (weak compositions, parents first), `FrameClock` |
| `LazyColumn` (SubcomposeLayout + item reuse + prefetch) | `Lazy.swift`: one composition per item, keyed; reuse pool by `contentType` (7 per type, as LazyList); prefetches the next item after the frame; scroll anchored to the first item's key |

### "Compiler plugin": `@Composable`

Swift has no compiler plugins, but Xcode runs macros. A function-body macro (SE-0415, Swift 6.0) rewrites
the body much as the Kotlin plugin does:

```swift
// you write
@Composable func Card(title: String, onTap: @escaping () -> Void) { Text(title); Button("Go", onClick: onTap) }

// it expands to
let __mc_c = MetalComposeRuntime.Composer.current!
let __mc_onTap = __mc_c.rememberLambda(<key> &+ 2, onTap)        // stable identity, latest closure
MetalComposeRuntime.restartable(<key>, [title, __mc_onTap]) {    // restart group + changed() + skip
    let onTap: () -> Void = { __mc_onTap.fn() }
    Text(title); Button("Go", onClick: onTap)
}
```

The other things the Kotlin plugin generates are handled without codegen:
- **Call-site keys:** every composable API takes `#fileID`/`#line`/`#column` default arguments, hashed by `siteKey`.
- **Groups around `if` branches:** each `remember`, `rememberCallback`, effect and node call is its own keyed
  group. Conditional code therefore never misreads another branch's slots.

You can also skip the macro and write `Restartable(params...) { body }` by hand.

## State, lifecycle and interop

| Question | Answer |
|---|---|
| Are lambdas auto-remembered? | Closure **parameters** of `@Composable` functions and built-ins (`Button`, `Modifier.clickable`) are memoized at the call site into a stable `Callback`/`LambdaBox`. Its `fn` is refreshed on apply, so children skip without ever calling a stale closure. A lambda you build in a body and hand to a non-composable API is not memoized automatically; use `rememberCallback { }`. |
| `==` vs identity | Equatable values (structs, enums, `String`) use `==`, the equivalent of a Kotlin `data class`'s `equals`. Declare `Equatable` and Swift synthesizes it. Class instances use `===` (strong skipping's instance equality). Values that are neither (non-Equatable structs, closures) count as changed every time. |
| Classes and view models | `remember { MyModel() }` stores any class for the life of the call site. Implement `RememberObserver` (`onRemembered`/`onForgotten`/`onAbandoned`) for lifecycle hooks. Passing the object down compares by identity. |
| Molecule | `launchMolecule { Presenter(...) }` runs a value-returning `@Composable` presenter in its own UI-less composition. `molecule.value` is a StateObject (composables recompose), Observation-tracked (SwiftUI updates), and also available as `values` (AsyncStream) and `publisher` (Combine). Disposing or deinitializing the Molecule tears down everything the presenter remembered. |
| Lifecycle | `Lifecycle` (initialized → created → started → resumed) is driven by `ComposeView` from window attachment and app state, and exposed as `LocalLifecycle`. Use `LifecycleEventEffect`, `LifecycleStartEffect` and `LifecycleResumeEffect`. `ViewCompositionStrategy` picks dispose-on-deinit or dispose-on-detach. |
| `collectAsState` | Works on `AsyncSequence`, `Publisher`, and `CurrentValueSubject` (the StateFlow equivalent). `collectAsStateWithLifecycle` collects only while started. |
| Swift Observation | `observed { model.count }` recomposes only the calling scope when that `@Observable` property changes. It is explicit rather than automatic because nested `withObservationTracking` calls merge their reads into the parent, which would invalidate every ancestor scope. |
| Objective-C KVO | `observeAsState(object, \.keyPath)` turns an `@objc dynamic` property into state. |
| Combine `ObservableObject` | `observedObject(model)` acts like `@ObservedObject`. |
| Does it die with the composition? | Yes. Every bridge is a remembered `RememberObserver`: subscriptions, tasks and KVO observations are cancelled when the call leaves, the item is deactivated, or the composition is disposed. Observation's one-shot registrations hold the scope weakly. |

## Composer: SlotReader + ChangeList + SlotWriter (Compose's design)

The composer only reads the slot table. It walks the frozen table positionally; on the first key
mismatch in a parent it builds `Pending` key infos for the remaining old children, and each new child
takes the first unused info with its key (a `move(rank)` if others precede it) or is inserted.
Everything it decides is recorded as `SlotOp`s (enter / insert / move / skip / skipToEnd / remove /
appendSlot / setSlot / trimSlots / end) plus node changes, scope releases, observations, lambda
refreshes, RememberObserver callbacks and SideEffects, in a `PendingComposition`.

`apply()` replays the ops with `SlotWriter` over gap-buffer storage (`GapArray`), so cost scales with the
edits, not the table size. `abandon()` drops them; the table was never touched. `Composition.precompose`
exposes this, and LazyColumn prefetch composes the next item ahead and applies it only if it scrolls in.

## Rendering: Modifier.Node chain + retained layers

- **Modifiers** (Equatable, diffed by position into persistent per-node state):
  - layout: `padding`, `offset`, `offset { }` (placement-only reads), `size`/`width`/`height`, `sizeIn`/`widthIn`/`heightIn`,
    `required*`, `defaultMinSize`, `fillMax*`, `wrapContentSize`, `aspectRatio`, `layout { }`, `verticalScroll`/`horizontalScroll`;
  - parent data: `weight`, `align`, `matchParentSize`;
  - draw: `background` (color/brush + shape), `border`, `shadow`, `drawBehind`, `drawWithContent`, `drawWithCache`, `Canvas`;
  - layers: `graphicsLayer(scope)`, `graphicsLayer { }`, `alpha`, `clip`, `clipToBounds`, `rotate`, `scale`, `blur`;
  - pointer: `clickable` (with a pressed state), `onTap`;
  - custom nodes: `Modifier.then(element)` with `LayoutModifierNode`, `DrawModifierNode`, `PointerInputModifierNode`.
  - Every modifier also has a static starting form: `Modifier.fillMaxWidth()` or `.padding(16)`.
- **Phases.** Layout-phase reads (`offset { }`, `layout { }`, scroll value) re-measure or re-place only. Draw-phase
  reads (`drawBehind`, caches) re-record only their layer. Reads in a `graphicsLayer { }` lambda redraw the frame
  without re-recording anything (`OwnerObserver`).
- **Retained layers (`RenderNode`).** Each `graphicsLayer`, scroll container, lazy list and lazy item records its
  instances once, in layer-local points, into immutable GPU buffers. Transforms (translation, scale, rotation
  X/Y/Z with camera distance, transform origin), alpha and shape clip are per-layer uniforms. Scrolling a
  LazyColumn or a `verticalScroll` moves layers and re-records nothing.
- **Compositing**, following the Graphics Modifiers guide: `.auto` goes offscreen for alpha < 1 or a render
  effect, `.offscreen` always, `.modulateAlpha` multiplies per draw. Offscreen textures are cached and reused
  until the content signature changes, so alpha and transform animations only re-composite. `blur` uses MPS.
- **Frame timings:** `ComposeView.onFrame` reports per-phase milliseconds (frame clock, recompose,
  layout, record, encode) plus the GPU time of the last completed frame. `renderedFrameCount`, `isIdle`
  and `lastFrameRecordedLayers` are also available. The command buffer's completion handler holds only a small
  `GPUTiming` object and the frame semaphore, never the view.
- **Render thread:** deliberately left out for now. Encoding happens on the main thread; recordings are immutable
  buffers, so a Metal-native threading design can be added later without changing the recording model.

## v7: compiler, runtime and runtime-saveable at parity

- **MVCC snapshots** (`runtime/SnapshotCore.swift`): every state value lives in snapshot records.
  `Snapshot.takeSnapshot()`, `takeMutableSnapshot()`, `apply()` with conflicts and merge policies
  (`SnapshotMutationPolicy(equivalent:merge:)`), nested snapshots, `withMutableSnapshot`, `Snapshot.global`,
  `observe`, global write observers, record recycling. State can be written from any thread; apply
  notifications arrive on the main thread. Each composition pass runs in its own mutable snapshot, applied on
  commit and disposed on abandon, so an abandoned prefetch never leaks its state writes.
- **Dynamic CompositionLocals:** `compositionLocalOf` keeps the provided value in a state box, so only readers
  recompose. `staticCompositionLocalOf` keeps subtree invalidation. Also `providesDefault`, `providesComputed`,
  `compositionLocalWithComputedDefaultOf`, `CompositionLocalContext`.
- **`movableContentOf`** (plus parameter and receiver forms): state, scopes and nodes move with the content
  between parents in one composition, including out of a removed parent.
- **Runtime APIs:** `ReusableContent(key)`, `ComposeNode`/`Updater`, `rememberCompositionContext`,
  `Recomposer.currentState`/`close`/`awaitIdle`, `Composition.invalidateAll`/`recordModifications`,
  `withInfiniteAnimationFrameNanos`, tracing (`Composer.tracer`, `SignpostCompositionTracer`,
  `RecompositionCounter`).
- **Compiler (`@Composable` macro):** `@ReadOnlyComposable`, `@NonRestartableComposable`,
  `@ExplicitGroupsComposable`, `@Stable`/`@Immutable` (adds Equatable to structs/enums). Composable lambdas get
  their own restart group. Statements with `try` get their own call-site key. Compiler reports and metrics:
  set `ComposeCompilerReports.isEnabled = true`, then print `ComposeCompilerReports.report()`.
- **Bug fix:** content lambdas could go stale. A callee skipped when only the captured values of a content
  closure changed, so `Card { Text(name) }` kept the old name. Fixed with lambda tokens (see `LambdaBox`).
- **Process-death restore:** `ComposeView(restoredState:)`, `saveState()`, `saveState(to: NSUserActivity)`,
  `ComposeView.restoredState(from:)`. LazyColumn item state and scroll positions are included. Object keys
  (`key(...)`, lazy keys) now hash stably across launches.

## v6: near-parity areas finished

Everything that was partial but close is now at Compose parity (see `PARITY_GAPS.md`, rows marked ✅ with
priority —):

- **Runtime:** `mutableStateOf(v, policy:)` with `structural/referential/neverEqualPolicy`, `derivedStateOf(policy:)`,
  `mutableStateMapOf`, `mutableStateSetOf`, bulk `SnapshotStateList` ops, `snapshotFlow` (AsyncStream),
  `produceState`, `rememberCoroutineScope` (`TaskScope.launch`), free `withFrameNanos()`, variadic `key(a, b)`,
  observable `rememberUpdatedState`, `staticCompositionLocalOf`, and a `ComposeState<Value>` protocol.
  Call-site keys now hash the file name's bytes, so they're **stable across launches**.
- **Saveable:** `Saver`, `autoSaver`, `listSaver`, `mapSaver`, `rememberSaveable(saver:)`, `canBeSaved`, a
  property-list round trip for the registry, and the public `rememberSaveableStateHolder()` / `SaveableStateProvider(key)`.
- **Lifecycle:** `LifecycleOwner`, `LocalLifecycleOwner`, `LifecycleRegistryOwner(parent:)`, `currentStateAsState()`.
- **Layout:** `Arrangement` (Start/End/Center/SpaceBetween/Around/Evenly, `spacedBy`, `Absolute`) on Row, Column and
  LazyColumn; `Box(propagateMinConstraints:)`; `wrapContentWidth/Height`, `aspectRatio(matchHeightConstraintsFirst:)`,
  `requiredSizeIn`, `absoluteOffset/Padding`; `zIndex`; `onSizeChanged`, `onGloballyPositioned`, `onPlaced` with
  `LayoutCoordinates`; `Modifier.Node.onReset`/`invalidatePlacement`; the full `Constraints` helper API.
- **Scrolling:** horizontal scroll is routed (dominant pan axis), `isScrollInProgress`, `ScrollState.animateScrollTo`,
  `LazyListState.layoutInfo` / observable offset / `animateScrollToItem` / `requestScrollToItem`, `itemsIndexed`,
  `horizontalAlignment`, `userScrollEnabled`, and both scroll states are saveable.
- **Animation:** `Animatable` (animateTo, snapTo, animateDecay, bounds), `AnimationSpec` (spring with Compose constants
  and SwiftUI `.smooth/.snappy/.bouncy`, tween, keyframes, snap, repeatable, infiniteRepeatable), Compose and Core
  Animation easings, `TwoWayConverter`s, and `animate{Float,Int,Dp,Offset,Size,Rect,Color,Value}AsState` with
  `finishedListener`. Colors interpolate in Oklab, like Compose.
- **Graphics/text:** `Color(0xFF6650A4)`, `copy`, `lerp`, `luminance`, `compositeOver`; `drawLine` with `StrokeCap`;
  `FontWeight` 100–900, italic, serif/rounded/mono designs, Bold Text support; `Text(fontWeight:italic:fontDesign:)`.
- **Components:** `Button(role: .destructive/.cancel, controlSize:)`, SwiftUI style names.

**Behaviour changes to know when porting existing MetalCompose code:**
- `Row`'s default `verticalAlignment` is now `.top` (Compose's default). Pass `verticalAlignment: .center` where
  the old default was relied on.
- `animateFloatAsState`'s default spring is Compose's (no bounce, `StiffnessMedium` 1500); the old default was 400.
- `FontRole` is a struct (`.regular`, `.medium`, `.semibold`, `.mono` still work; add `weight:`/`italic:`/`design:`).
- `rememberLazyListState` and `rememberScrollState` are saveable now.
- A `LazyColumn` measured with unbounded height now fails with a clear message, as in Compose.

## Theme and saved state

- `ColorScheme.resolve(traits)` uses UIKit's semantic colors: label, background, grouped backgrounds, fills,
  separators, tint and system colors, resolved for dark mode and increased contrast. `Typography` uses UIKit's
  preferred fonts, Large Title through Caption 2, so it follows Dynamic Type. `ComposeView` provides both and
  updates them on trait changes. Use `Theme.colors`/`Theme.typography` and override with `ComposeTheme { }`.
- `rememberSaveable { mutableStateOf(false) }` survives a LazyColumn item scrolling away and back: each item
  key gets a `SaveableStateRegistry`, saved before the slot is recycled and restored when that key is next
  composed. Plain `remember` still resets on scroll-out, as in Compose.

## Memory management

- **No ownership cycles:** composition → table → scope → block; scope → composition and anchor (weak);
  state → nothing (the per-composition `ScopeMap` maps state IDs to scopes). Lazy item compositions are owned by
  the list's host, which is a remembered `RememberObserver`, so removing the list disposes them.
- **Removal is deterministic:** removed groups release their scopes (anchors, blocks, observations) and forget
  remembered observers in the same apply pass.
- **Reuse instead of reallocation:** off-screen items keep their node trees in a bounded pool; reuse re-runs
  `update` setters, which only invalidate when a value actually changed.
- **Layout caching:** each node caches its measurement until `requestLayout` or new constraints arrive.
- **Renderer:** triple-buffered instance ring (never blocks the main thread); per-frame `autoreleasepool`;
  ordered batches; lazy lists clip on the GPU; atlas pages are marked volatile at idle; memory warnings trim the
  atlas and buffers.
- **Host:** weak display-link proxy, 0 Hz when idle, frame-clock-driven animation and fling.

## Differences and gaps (honest list)

- **State:** MVCC snapshots and thread-safe state; composition itself still runs on the main thread, and there
  is no `PausableComposition` yet.
- **Movable content** moves only within one composition (not into or out of lazy items).
- **Layout callbacks:** `LayoutCoordinates` positions don't include `graphicsLayer` transforms.
- **Not implemented yet:** multi-line text and wrapping, `Image`, LazyRow and grids, sticky headers,
  rubber-band overscroll, gesture detectors beyond tap and drag, accessibility, text input, `movableContentOf`,
  custom `Layout`/`SubcomposeLayout`, transitions/`AnimatedVisibility`, and paths in DrawScope.
  The full list with priorities and build order is `PARITY_GAPS.md`.
- **Layers:** clip inheritance across rotated ancestors uses a screen-space scissor (bounding box). Hit testing
  ignores `graphicsLayer` transforms.
- **Body macros:** a body macro can't be applied to closures, and only one can go on a function. Methods using
  `self` inside `@Composable` need explicit `self.` (the body becomes an escaping closure).
