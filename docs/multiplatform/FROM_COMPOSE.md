# If you know Compose

Names, behaviour and folders follow Jetpack Compose 1.13.1. This page has what is different, and what surprises people.

## What may confuse you

**A plain `for` loop needs `key`.** Kotlin's compiler puts a group around every `if` and every turn of a loop. Here a value belongs to its place in the code, so turns of one loop are told apart only by their order. Without a key, a state can end up with the wrong row when rows come, go or move:

```swift
for movie in movies {
    key(movie.id) { MovieRow(movie) }
}
```

An `if` needs nothing: what is after it keeps its state when it turns on or off.

**A class that changes inside looks unchanged.** Parameters are compared with `==` when they are `Equatable`, and objects by identity. A composable that is given the same object is skipped and shows the old value. Use a struct, or keep what changes in `mutableStateOf`. You don't need `@Stable` or `@Immutable`.

**`Color(0x112233)` is invisible.** The first two digits are the alpha, as in Compose: write `Color(0xFF112233)`.

**Two ways to give a text size.** `fontSize: .sp(16)` grows with the reader's text size setting. `TextStyle(size: 16)` is always 16 points.

**A debug build stops where a release build goes on (Apple).** An endless height in a scroll container, measuring twice, or saving what can't be saved stops a debug build with Google's message. On Android and Linux such mistakes always stop the app, as Compose does.

**`remember` keeps anything, `rememberSaveable` only what can be written down.** Numbers, text and lists of them are fine. An open connection or a player is not: `remember` it, and save what you need to open it again.

**A first `size` can be ignored.** The outermost element of a `ComposeView` fills the view, as in Compose. Put it in a `Box` to keep its own size.

**Debug builds are slow.** Much more so than Kotlin's. Judge speed in a release build, on a device.

## What Swift changes

| Compose | Here | Why |
|---|---|---|
| `var count by remember { mutableStateOf(0) }` | `let count = remember { mutableStateOf(0) }`, then `count.value` | Swift has no delegated properties |
| `@Composable` on lambdas and types | Only on functions | A Swift macro can't be put on a closure. Content closures work without it |
| Composable methods | Write `self.` in full inside a `@Composable` method | The macro moves the body into a closure |
| `suspend` functions, `Dispatchers`, `Flow` | `async` functions, tasks and actors, `AsyncSequence` | Swift's own way. `LaunchedEffect(key) { _ in … }` runs a task: check `Task.isCancelled` in loops |
| `data class` with `copy` | `struct` with `@DataClass` | |
| `RuntimeShader(agsl)` | `RuntimeShader(msl, agsl: …)` | Apple has Metal, Android AGSL. Linux has neither yet |

A function can have only one macro that rewrites its body.

## What we do differently on purpose

- **Apple's feel on Apple.** Scrolling, buttons, segments, glass, sheets and default shadows on iPhone, iPad, Mac and Apple TV are timed and measured against Apple's controls, not Android's. Android follows Google.
- **Movable content** moves between the compositions of one screen as in Compose. Its bodies all run again after a move. Where the new place is composed during layout before the old one has let go, it is filled after layout, in the same frame. A `SubcomposeLayout` slot kept for reuse gives its movable content up. Between two `ComposeView`s it starts fresh.
- **Saved keys** come from the place in the code and the keys around it, without Compose's position of each group.
- **Pasting long styled text.** Compose 1.13.1 can damage styles when more than 500 characters are missing in its buffer. Ours makes enough room.

## Not here

- What Google has marked as given up (deprecated), and experiments it keeps switched off.
- Material 3 alphas: only the stable version is ported.
- On Linux: scroll bars, dragging to other apps, runtime shaders and screen readers.

Something else differs? That is a bug: please open an issue with Compose's behaviour beside ours.
