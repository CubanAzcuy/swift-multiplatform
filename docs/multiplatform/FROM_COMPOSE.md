# If you know Compose

Names, behaviour and folders follow Jetpack Compose 1.13.1. This page has what is different, and what surprises people.

## What may confuse you

**A plain `for` loop needs `key`, as in Kotlin.** A value belongs to its place in the code, and in a loop also to the turn: first row, second row. Without a key, a state stays with its position, so it ends up with the wrong row when rows come, go or move:

```swift
for movie in movies {
    key(movie.id) { MovieRow(movie) }
}
```

An `if` needs nothing: what is after it keeps its state when it turns on or off.

**A class that changes inside looks unchanged.** Parameters are compared with `==` when they are `Equatable`, and objects by identity. A composable that is given the same object is skipped and shows the old value. Use a struct, or keep what changes in `mutableStateOf`. You don't need `@Stable` or `@Immutable`.

**`Color(0x112233)` is invisible.** The first two digits are the alpha, as in Compose: write `Color(0xFF112233)`. A colour from three numbers without names takes parts from 0 to 1: Kotlin's `Color(255, 0, 0)` is `Color(red: 255, green: 0, blue: 0)`.

**Two ways to give a text size.** `TextStyle(fontSize: 16.sp)` grows with the reader's text size setting. `TextStyle(size: 16)` is always 16 points.

**A debug build stops where a release build goes on (Apple).** An endless height in a scroll container, measuring twice, or saving what can't be saved stops a debug build with Google's message. On Android and Linux such mistakes always stop the app, as Compose does.

**`remember` keeps anything, `rememberSaveable` only what can be written down.** Numbers, text and lists of them are fine. An open connection or a player is not: `remember` it, and save what you need to open it again.

**What `rememberSaveable` keeps can start fresh after you edit the code.** Its name comes from the place in the code, so a new build in which that file changed may not find it. The same build finds it each time. Keep drafts, settings and logins in the app's storage.

**A first `size` can be ignored.** The outermost element of a `ComposeView` fills the view, as in Compose. Put it in a `Box` to keep its own size.

**Debug builds are slow.** Much more so than Kotlin's. Judge speed in a release build, on a device.

## What Swift changes

| Compose | Here | Why |
|---|---|---|
| `var count by remember { mutableStateOf(0) }` | `@Remembered var count = 0`, or `let count = remember { mutableStateOf(0) }` and `count.value` | Property wrappers in place of delegates |
| `val text by viewModel.text` | `@By(viewModel.text) var text` | |
| `@Composable` on lambdas and types | Only on functions | A Swift macro can't be put on a closure. Content closures work without it |
| Composable methods | Write `self.` in full inside a `@Composable` method | The macro moves the body into a closure |
| `suspend` functions, `Dispatchers`, `Flow` | `async` functions, tasks and actors, `AsyncSequence` | Swift's own way. `LaunchedEffect(key) { _ in … }` runs a task (for `LaunchedEffect(Unit)` write `LaunchedEffect(true)`): check `Task.isCancelled` in loops |
| `data class` with `copy` | `struct Search: DataClass`, then `copy` | A protocol in the runtime |
| `RuntimeShader(agsl)` | `RuntimeShader(msl, agsl: …)` | Apple runs the Metal source, Android (from 13) and Linux the AGSL one |

A function can have only one macro that rewrites its body.

## What we do differently on purpose

- **Apple's feel on Apple.** Scrolling, buttons, segments, glass, sheets and default shadows on iPhone, iPad, Mac and Apple TV are timed and measured against Apple's controls, not Android's. Android follows Google.
- **Movable content** moves between the compositions of one screen as in Compose. Its bodies all run again after a move. Where the new place is composed during layout before the old one has let go, it is filled after layout, in the same frame. A `SubcomposeLayout` slot kept for reuse gives its movable content up. Between two `ComposeView`s it starts fresh.
- **Saved keys** come from the place in the code, the turn of each loop and the keys around it. Compose uses the position of each group instead. Both find the same value again after a restart.
- **Pasting long styled text.** Compose 1.13.1 can damage styles when more than 500 characters are missing in its buffer. Ours makes enough room.

## With a remote or a keyboard: the row that opened a page

As in Compose, Back does not bring the focus back by itself. The app says it in three places:

1. The list: `LazyColumn(Modifier.focusRequester(rows).focusRestorer())`. It remembers the row the focus leaves. A lazy list and anything
   that scrolls is a focus group already: with a `focusGroup()` of your own around it, that inner group is remembered instead of the row,
   as in Compose. A plain `Row` or `Column` needs `.focusRestorer().focusGroup()`.
2. The page that opens takes the focus when it comes: a button, or the page itself with `focusRequester(page).focusable()` and
   `LaunchedEffect(true) { _ in page.requestFocus() }`. Without this the list never hears that the focus left.
   This needs the list to be there still, as it is during a transition. If the pages change at once, call `rows.saveFocusedChild()`
   before the change.
3. The list asks for it when it is back and has its rows: `LaunchedEffect(true) { _ in rows.requestFocus() }`.

Ask only when `LocalInputModeManager.current.inputMode == .keyboard`, which a remote is too; by finger nothing should be marked.

## Not here

- What Google has marked as given up (deprecated), and experiments it keeps switched off.
- Material 3 alphas: only the stable version is ported.
- On Linux: scroll bars and dragging to other apps (dropping from them works). Screen readers need AccessKit (`Tools/get-accesskit.sh`, then `PKG_CONFIG_PATH`).

Something else differs? That is a bug: please open an issue with Compose's behaviour beside ours.
