# Speed: what must survive a Compose update

This library follows Google's files, so an update to a newer Compose replaces code file by file. The places below differ from Google's on purpose, because Swift is slow where Kotlin isn't, or because we draw with Metal ourselves. **A straight copy of Google's new file would undo them without failing to compile, and mostly without failing a test.**

They aren't all in the drawing code, and Android's drawing isn't safe either. Only the Metal drawing has no counterpart in Compose.

| Group | Does a Compose update touch it? |
|---|---|
| 1. Runtime | yes |
| 2. Layout and modifiers | yes, the most at risk |
| 3. Lists and text | yes |
| 4. Drawing on Android and Linux | yes |
| 5. Drawing with Metal (Apple) | no |

## When you update

1. Before you replace a file, search this page for its name.
2. Take over what Google changed in behaviour, and keep what is listed here.
3. Run the tests named here, then measure before and after: a release build, a real device, beside the same page in official Compose. On Android `Platforms/Android/MiniApp/bench/counters.sh SERIAL 3 dashboard` does both apps in turn (also `document` and `feed`).
4. Compare **instructions and cycles for each frame**, not only milliseconds: those follow the clock speed the device picks. On a Pixel 3 with `counters.sh`, instructions repeat within about 1 % and cycles can differ by 10 % or more from run to run.
5. If Google's new way is faster here too, take it and change this page.

## 1. Runtime

| Keep | Why | Where | Guarded by |
|---|---|---|---|
| `remember` and effects with one to three keys compare them as their own type | A list of `Any` puts each key in a box, in every pass | `Composer.swift`, `Effects.swift`, `SlotTable.swift` | `RememberTypedKeyTests`, `EffectTypedKeyTests` for what they answer |
| A number as `key` has no box around it | Boxing and comparing them was 3 % of the live dashboard. A boxed key and a plain one must still find the same group and the same saved values | `Composer.swift`, `MovableContentStore.swift` | `RuntimeParityTests` for what it finds |
| No `as AnyObject`, `as?` or `is` on paths that run for every slot | They ask the Swift runtime each time. Take care: a value behind an optional protocol type is boxed, and the short way once crashed on it | `Composer.swift`, `SlotTable.swift` | `FastPathTests`, `AuditFindingsTests` for what they answer |
| A run of frames (`FrameClock.frames`) waits with the same two closures each time, and the clock's two lists of waiters take turns | Each animation made a closure, and the clock a list, in every frame | `Recomposer.swift` | speed only |
| A provider in which nothing changed hands down the map of the pass before, and a node asks first whether it has that very map (`isSameLocalMap`, Kotlin's `===`) | On the full dashboard on a Pixel 3 every node compared every composition local in every frame: 5.8 % of the main thread | `Composer.swift`, `LayoutNode.setLocals` | `CompositionLocalTests.testUnchangedProviderKeepsItsMap` |
| Apply observers are kept in order, and nothing looks for derived states while there are none | Each write of an animation sorted the observers and copied the set of changes | `SnapshotCore.swift` | speed only |
| A group's record is read field by field | A copy counts the references of all it holds | `Composer.swift` | speed only |
| The slot table moves anchors and group ends once for a run of inserts, and finds groups faster | Dropping half of 4,000 rows: 3,755 to 120 ms on a Mac | `SlotTable.swift` | `SlotTableTests` for what it answers |
| What is below a static local runs again only when a static value changed | Otherwise every provider that runs again would take its whole subtree along | `Composer.swift` (`StaticLocalsStamp`) | `CompositionLocalTests`, `AuditFindingsTests` for what is run |
| The page's content is a group of its own that can be skipped (`Restartable`) | A value of the view that changes runs what reads it, not the whole page. Every page was built twice at the start before | `ComposeView.swift`, `ComposeView.android.swift` | `testAPageIsBuiltOnceAtTheStart` |
| Closures are compared by what they captured | Without it, whatever takes a button's action is never skipped. A check that refused every pair went unnoticed for a while | `ClosureEquality.swift` | `ClosureEqualityTests`, `SkippingTests` |

## 2. Layout and modifiers

| Keep | Why | Where | Guarded by |
|---|---|---|---|
| `@WeakNode` and `NodeLink`, never `weak`, for elements and layers | After the first `weak` reference Swift counts all references of that object in a table beside it, for good. Together with the next row and texts recorded a run at a time: 5.6–5.8 to 4.5–4.7 million cycles a frame on an iPad's dashboard | `NodeLink.swift`, used wherever an element is pointed at | `NodeLinkTests` |
| `@exclusivity(unchecked)` on plain numbers of an element | Swift checks every access to a class's variable. Only for numbers and arrays that no code of others can reach meanwhile | `LayoutNode.swift` | speed only |
| Large kinds of modifier are `indirect` | One large kind makes every element as large as itself, and each copy too | `Modifier.swift` | speed only |
| A modifier chain gets room for four elements at once | Otherwise it moves after the first, the second and the fourth | `Modifier.swift` | speed only |
| `setModifier` compares each element once, and hashes parent data only where it changed | It runs for every element that is composed again | `LayoutNode.swift` | speed only |
| A chain whose places all keep their kind is updated where it is, as Google's `NodeChain.updateFrom` (`keepsPlaces`) | The long way made a dictionary, a list and a set for each element with a node that changed. Not measured yet | `LayoutNode.diffSlots` | `testAChainOfTheSameShapeIsUpdatedInPlace` |
| `setModifier` and `invalidateAllDrawing` make no list of an element's layers (`layerSignature`, `markLayersDirty`) | Up to five lists for each changed element with a layer, as of a list's row or an animated `graphicsLayer`. Not measured yet | `LayoutNode.swift` | speed only; `testALayerIsKeptWhileItsElementIs` for what it does |
| A draw node is recorded with no list of itself, and no local function | A list, a function's context and a closure for each draw node in each recording; now the closure. Google's draw walk makes no list. Not measured yet | `LayoutNode.recordChain` | `testDrawNodesAreAroundWhatFollows` for the order |
| An element keeps its arrays (`chainSizes`, `childOffsets`) when its size changes | New ones each time cost 4.5 % of the instructions on a Pixel 3, together with texts that are drawn without a copy | `LayoutNode.swift` | speed only |
| No closures or local functions inside measuring and recording | One of them puts its variables on the heap for every element, also where it isn't used | `LayoutNode.swift` | `testAMeasurableNeedsNoPlaceOnTheHeap` |
| One closure hears all state reads of layout and drawing | One for each element was a new object each time | `LayoutNode.swift`, `OwnerSnapshotObserver.swift` | `testReadersOfAStateAreCountedOnceAndForgotten` |
| Placement callbacks are looked for only where a modifier has one (`hasPlacementCallbacks`) | Most elements have none, and it is asked for each one that is placed | `LayoutNode.swift`, `ModifierSnapshot.swift` | speed only |
| `rootOwner`, `depth` and the surrounding layer are remembered until the tree changes | Otherwise each question climbs to the top | `LayoutNode.swift` | speed only |
| A touch asks the layers for the properties they were drawn with (`resolved`), and finds what scrolls in both directions in one walk (`scrollHit`) | Every level of the page searched its elements up to three times and ran the app's `graphicsLayer` blocks: on a grid of posters the first two events of a swipe took 3.4 and 8 to 10.6 ms on an S25, now about 1 and 0.6 to 1.6 ms (Hour Glass's traces) | `LayoutNode.swift`, `Recorder.android.swift`, `PointerEvent.swift`, `ComposeView.android.swift` | `TouchWalkTests` |
| On Apple a pointer gives one event a frame, with the earlier samples as `historical`, as on Android | A 120 Hz finger or a Pencil sent several events through the whole page in each frame. Not measured yet | `ComposeView.swift` (`dispatchTouches`) | speed only |

## 3. Lists and text

| Keep | Why | Where | Guarded by |
|---|---|---|---|
| Rows that scroll away are kept by content type and used again; the next ones are prepared ahead | Building a row takes far longer than a frame has left. On iPhone it is prepared in one go, on Android and Linux in pieces, as Google's | `LazyColumn.swift` | `NestedPrefetchTests`, `testAPrefetchGivenUpHoldsNothing` for what it does |
| Each row draws into a layer of its own (`isolate`) | Scrolling moves the layer, nothing is recorded again | `LazyColumn.swift` | speed only |
| Custom lazy layouts use rows again by content type, on Apple too | Building a row costs far more than filling one | `LazyLayout.swift` | `testACustomLazyLayoutReusesSlotsByContentType` |
| A native view with `onReset` goes to the next row from the same place in the code: `AndroidView`, and `UIKitView` on Apple | Making a native view costs more than filling one. At most 7 wait for each place; they go when the list does | `AndroidView.android.swift`, `UIKitView.swift` | `NativeViewReuseTests` |
| A plain text keeps its last layout **over** our shared store | As Google's. Only the height changes: 5.5 to 2.8 µs for a label, 11.7 to 2.8 for a paragraph | `ParagraphLayoutCache.swift`, `TextLayout.apple.swift`, `TextLayout.android.swift` | speed only |
| A text's drawing data is read where it is, not copied | A large struct in a class is copied at each read, unless it is a `let` | `LayoutNode.swift` (`TextBox`) | speed only |

## 4. Drawing on Android and Linux

| Keep | Why | Where | Guarded by |
|---|---|---|---|
| A frame looks only at the layers that changed and those they are in (`touched`, `always`) | The walk over all layers was 8 % of the main thread's work on a page where one layer moves. Whatever changes what a layer writes has to call `touch()` | `Recorder.android.swift` | `LayerVisitTests`; `HeadlessHost` checks after every frame of every test that no changed layer is passed by |
| A frame is one list of numbers that Kotlin (Android) or C++ (Linux) replays | A call from Swift into Java for each thing drawn would cost far more than the drawing. What Google draws with a call on `Canvas` becomes a command here | `Recorder.android.swift` | speed only |
| A frame in which nothing changed isn't drawn | The frame runs in Choreographer's callback, and Android is asked to draw the window only when something was recorded or moved. An animation that waits, or a state nobody shows, costs no drawing | `AndroidUiFrameClock`, `ComposeView.android.kt` | speed only |
| A picture from the memory cache is sent to the graphics memory before it is drawn (`ImageBitmap.prepareToDraw`, called by Tile) | Android drops the texture of a picture that isn't on the screen. Sent again while drawing, one of 821x462 took 4 to 5 ms of a frame on a Galaxy S25. What the change gains isn't measured yet | `ImageBitmap.android.swift`, Tile's `AsyncImagePainter.swift`, `Bridge.prepareImage` in swift-multiplatform-android | `ImageBitmapPrepareTests` for the call only |
| Linux: a blur with a smaller input is filtered at its own size and then enlarged; what holds it is never kept as a picture (`setContentLive`, not in Skiko) | Under a scaled canvas Skia filters every pixel of the window. A quarter of the pixels: 16 to 36 % less time, drawn by the processor. Not measured on a graphics chip | `haze.cpp` (`drawSmall`), `node/RenderNode.cpp` | `SkiaHazeTests.testASmallerInputIsLessWork` |

A new command needs a reader on both sides: in the Android repository and in Linux's player.

## 5. Drawing with Metal (iPhone, iPad, Mac, Apple TV)

An iPad's graphics chip has to work out every see-through pixel and all that lies under it. These took the app's share on the live dashboard from about 8 to 2 ms a frame (iPad Air 4).

| Keep | Pixel work on an iPad Air 4 | Where | Guarded by |
|---|---|---|---|
| The inside of a large opaque shape is drawn without blending, also when a clip leaves it whole | dashboard 8.2–8.5 to 4.2 ms | `MetalRenderer.swift`, `Shaders.swift` | `SplitRectTests` for the picture |
| Plain rounded shapes and unclipped text have small shaders of their own | dashboard 4.2 to about 2 ms | `Shaders.swift`, `MetalRenderer.swift` | `SplitRectTests` for the picture |
| Outlines draw only their frame; a box rounded by its clip is a rounded box | large file 5.0 to 2.2–2.8 ms | `MetalRenderer.swift`, `Shaders.swift` | `SplitRectTests` for the picture |
| A plain background over the whole screen is the colour the screen is cleared to | large file 2.8 to 2.2 ms | `FrameBuilder.swift`, `MetalRenderer.swift` | `SplitRectTests` for the picture |
| A straight clip on whole pixels is cut by the chip, not by a shader | no clear change measured | `FrameBuilder.swift` | `StraightClipTests` for the picture |
| Only large frames are encoded on several threads (`parallelEncodeThreshold`) | not chip time: for small ones, and even to ask for the number of cores, it costs more than it saves | `MetalRenderer.swift` | `ParallelEncodeTests` for the picture |
| One frame is left out when a frame too many waits for the screen | not chip time: a change is seen 45 to 28.5 ms after it is sent. Measured at 60 Hz only | `WaitingFrame.swift` | `WaitingFrameTests` |
| Glass works out the direction of its edge only near the edge, and reads what lies behind once where nothing is bent | not measured yet. The flat middle of a large piece of glass is most of its pixels | `Shaders.swift` (`glassPixel`) | `NativeLookTests` and the glass pictures for the look only |

## Google's design or ours

Both were built and timed on a Mac, each alone in a small program: these are not frame times. Don't swap one for the other without measuring again.

| Part | We use | Result |
|---|---|---|
| Who reads which state (`ScopeMap`) | Google's | 0.43 against 0.7 µs |
| Open snapshots (`SnapshotDoubleIndexHeap`) | Google's | 1,000 open: 1.2 against 14.9 µs |
| Styles in a text (`IntIntervalTree`) | Google's | 100 styles: 0.09 against 1.33 µs an edit |
| Places of all elements (Google's `RectList`) | ours | 1,000 elements scrolled: 0.6 against 5.7 µs |
| Taps on a path (Google's `IntervalTree`) | ours | 1.6 to 3 times faster |
| Spans of a grid | ours | 2.5 against 4.3 µs |
| Lists, maps and sets in state | Swift's own | reading is several times faster. Google's wins for very large ones that change often |
| Google's linked slot table | not used, Google keeps it off | about a quarter less work in a trial, but far slower when very long lists change order. Look again when Google turns it on |

## Tried, and not worth it

- Square boxes on whole pixels as one draw: 0.05 ms less, and edge pixels changed colour.
- Two screen buffers instead of three: half the frame rate.
- Skipping the stencil buffer: costs nothing as it is.

## Undecided: a thread of its own for drawing (Apple)

Off unless built with `MC_RENDER_THREAD`. Both ways stay until they are measured on more devices. So far, on an iPad Air 4 at 60 Hz: 1.3 ms (dashboard) and 2.3 ms (large file) a frame less on the main thread, the total work the same or up to 1.5 ms more, no frames lost either way. Still to measure: a page that keeps the main thread busy, and 120 Hz.

## Add to this page

When a change makes something faster in a way Google's file doesn't, add a line here in the same commit: what to keep, why, the file, and what you measured. If a test can catch its loss, write that test. The tests named above mostly check that the picture or the answer is right, not that it is fast. So measure after every update: a green test run doesn't show that a speed change is still there. "Speed only" means that no test looks at it at all.
