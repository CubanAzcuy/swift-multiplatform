# Platform features: accessibility, text selection and input, native views

What each platform must do beyond drawing. It fills gaps in the multi-platform plan. API choices marked **(verify)**
are proposals from reading the plan and the iOS code; prove them with a small spike before building on them.

Rule for all three: shared Swift owns the state and the behaviour, the platform supplies a thin bridge. No feature is
done on a platform until its check at the end of the section passes there.

## Where things stand

| Area | Apple today | In the multi-platform plan |
|---|---|---|
| Accessibility | Done: `Semantics.swift` (shared model), `AccessibilityBridge.swift` (UIAccessibility) | One line each: TalkBack, AccessKit. No mapping, settings or tests |
| Text selection | Done: `SelectionContainer.swift`, `BasicTextField.swift`; tied to UIEditMenu, loupe, UIView | Missing |
| Text input / IME | Done: `TextInputHost.swift` (UITextInput) | Named for Android and SDL3, no contract |
| Native views | Done: above Compose, or behind it through a cleared hole (`UIKitInteropProperties`) | Good on modes per platform; no shared layering or touch rules |

**Correction to the plan.** Its backend table says Android inherits TalkBack, autofill and IME by living in the view tree.
A `ViewGroup` that draws its own content gets the transport, not the implementation. It must provide an
`AccessibilityNodeProvider`, an `InputConnection` and virtual autofill structure itself. Only embedded real `View`s
get them for free. Jetpack Compose is in the same position: see section 4.

## 1. Accessibility

### Shared
- `SemanticsNode` / `SemanticsPropertyReceiver` stay the only source. Remove `UIImage` from `LargeContent`.
- New protocol `AccessibilityBridge`: tree changed (with changed node ids), announce, pane changed, focus request.
  Actions come back as (node id, action, arguments).
- Node ids must be stable across recomposition and lazy reuse.
- Build the tree only while an assistive technology or a test asks for it.
- System settings go through one shared type: font scale, bold text, contrast, reduce motion, reduce transparency,
  colour inversion, screen reader running.

### Per platform

| | Android | Linux | Windows | Terminal |
|---|---|---|---|---|
| Bridge | `AccessibilityNodeProvider` on the host view, virtual node ids | AccessKit → AT-SPI2 | AccessKit → UI Automation | None: see below |
| Screen reader to test | TalkBack | Orca | Narrator, NVDA | Terminal's own |
| Explore by touch | Hover events → hit test the semantics tree | – | Touch through UI Automation (verify) | – |
| Events we must send | Content changed, scrolled, text and selection changed, pane state changed, focus: from a diff of the semantics tree | AccessKit tree updates | AccessKit tree updates | – |
| Settings source | Configuration, AccessibilityManager, animator scale | Desktop portal settings (verify) | System parameters, UI Settings (verify) | `NO_COLOR`, colour depth |

Terminal cells carry no semantics. Provide full keyboard use, a visible focus, no meaning by colour alone, and a
plain linear output mode.

### Mapping every bridge must cover
role · label, state, value, error, heading · selected, toggled, disabled, password · click and long click with labels ·
custom actions · progress and set progress · scroll by and to index · collection and item info · expand, collapse, dismiss ·
live regions and announcements · pane titles · traversal order and groups · merged and cleared semantics ·
editable text: set text, set selection, move by character, word and line · focus.

### Check
1. Shared tests on the semantics tree run on every OS.
2. Bridge tests read the tree back through the platform's API and compare with the shared tree.
3. A person walks one form and one long list with the screen reader. Automation can't replace this.

## 2. Text selection and text input

### Shared
- Move out of UIKit: selection state, hit testing, word and paragraph boundaries, multi-paragraph and lazy-list selection,
  handle dragging, edge auto-scroll, undo, `TextFieldState`.
- Text offsets are UTF-16 (`NSRange`) today and Android also uses UTF-16. Keep UTF-16 in the shared API; convert to UTF-8
  only at the Skia and AccessKit edges. Never split a grapheme.
- Bidirectional text: a selection is a list of rects, several per line where left-to-right and right-to-left runs mix. A caret is
  an offset plus an affinity, because one offset can have two places on screen. Arrow keys move visually through a
  function of the text layout; nothing may assume that offset + 1 is to the right. The iOS code already splits selection rects by
  run; affinity has to be added.
- State, hit testing and geometry stay in shared Swift. Menus, magnifiers and pointer shapes are always the platform's.
- New protocols:
  - `TextToolbar`: show at rect with cut, copy, paste, select all, plus platform extras; hide.
  - `Clipboard`: read and write plain text first, then rich types. Must allow async reads.
  - `SelectionAppearance`: colours, handle shape and hit area, or no handles.
  - `TextMagnifier`: optional.
  - `PlatformTextInput`: start, stop, state changed, cursor rect; edit commands come back. One contract for every IME.

### Behaviour

| | Android | Linux | Windows |
|---|---|---|---|
| Start by touch | Long press selects a word, two teardrop handles | Same shared touch rules | Same shared touch rules |
| Start by mouse | Drag; double click word, triple click paragraph | Same | Same |
| Menu | Floating `ActionMode` | Right-click menu drawn by us | Right-click menu drawn by us |
| Magnifier | `android.widget.Magnifier` (needs a check with our renderer) | None | None |
| Pointer | I-beam `PointerIcon` over text | I-beam cursor | I-beam cursor |
| Clipboard | `ClipboardManager` | SDL3; also primary selection with middle-click paste | SDL3 |
| Word moves | Ctrl+arrow | Ctrl+arrow | Ctrl+arrow |
| IME | `InputConnection`: composing text kept in step with `TextFieldState`, batch edits, `CursorAnchorInfo` | SDL3 text input, caret rect through `SDL_SetTextInputArea` | Same as Linux |
| Autofill | Virtual `ViewStructure` with hints, focus and value changes to `AutofillManager`, values routed back | – | – |
| Extras | Smart text actions, stylus handwriting, spell check | – | – |

Terminal: shared keyboard and mouse selection. Copy with OSC 52. Holding Shift usually leaves selection to the terminal.

### Check
- Shared tests: emoji with modifiers, combining marks, CJK composition, right-to-left and mixed text, selection across items that
  scroll away.
- Per platform: compose Japanese or Chinese, paste from another app, select by touch and by mouse.
- iOS selection behaviour and speed must not change.

## 3. Native views and punch-out

### Shared
Names follow the plan's `PlatformViewHost`:
- `overlayAbove`: the native view is above Compose, except popups and dialogs. iOS default today.
- `holePunchBehind`: the native view is behind; Compose clears a hole and can draw over it.
- `externalTexture`: the native content is a texture in our scene. Full clipping, alpha, transforms and z-order.
- `inTree` (new, Android): the view is drawn in order with Compose content.

Rules every host keeps, taken from the iOS behaviour:
- Native views stack by Compose draw order and `zIndex`. Popups and dialogs are above all of them.
- The hole follows the element's clip, rounded corners and ancestor clips.
- A rounded hole is not a rounded view. With `holePunchBehind` the corners look round only because opaque Compose pixels cover
  them. Real alpha, clipping or rotation of the native content needs `inTree` or `externalTexture`, never a `SurfaceView`.
- Touch goes to the topmost thing under the finger. If a Compose scroll wins the drag, the native touch is cancelled.
- Position, clip and hole change in the same frame.
- Focus and accessibility order pass through the native view at its place in the tree.
- Views are reused in lazy lists, and released when they leave the composition.

### Per platform

| | Default | Punch-out | Texture | Known limits |
|---|---|---|---|---|
| Apple | `overlayAbove` | Built | Not built | Moving views need a synced present once there is a render thread |
| Android | `inTree` | `SurfaceView`: video, DRM, HDR | `TextureView` | Compose does this today (section 4); prove it with our renderer in the trial |
| Linux Wayland | `externalTexture` (DMA-BUF) | Subsurface below, transparent window area | DMA-BUF import | Few embeddable toolkits; web view needs its own project |
| Linux X11 | `overlayAbove` child window | No | – | Lowest priority |
| Windows | `overlayAbove` child window | DirectComposition visual below | DXGI shared texture | A child window always covers our drawing |
| Terminal | – | – | Kitty graphics protocol for images | No native views |

### Check
Port `InteropLayerTests` as a shared list of cases: order, clip, rounded hole, popup above, touch on each layer, scroll with
no visible drift, reuse in a list. First real views: web view, video, map (Android), text field.

## 4. Hooking into Android the way Compose does

The file-by-file plan and the measurements are in [ANDROID_PORT.md](ANDROID_PORT.md).

Read from the androidx.compose.ui and foundation 1.12.1 sources (Apache 2.0).

### Compose has no privileged access
Compose is an ordinary library. `AndroidComposeView` is a `ViewGroup` that overrides public `View` methods. It draws everything
itself, and builds accessibility, input and autofill by hand. The accessibility class alone is about 3,700 lines. A few
places use reflection on hidden methods; we should not copy those.

Being Kotlin on the Android runtime gives it one real advantage: Android can only call a class that lives in that
runtime. Swift can't override `View.onCreateInputConnection`. So we need a thin Kotlin host, and every call between the two
crosses JNI. That is a cost to manage, not a barrier.

- Kotlin host: overrides, Android objects, and nothing that decides behaviour.
- Swift: all state, layout, semantics and hit testing.
- Down (Swift to Kotlin): one direct buffer per frame, as the plan has it, plus a buffer for the semantics changes.
- Up (Kotlin to Swift): batched pointer events; single calls for input, focus and accessibility actions.
- Kotlin keeps a copy of the last semantics tree, so a TalkBack query does not cross into Swift for each node.
- Parts of the AOSP Kotlin can be ported into the host with their Apache headers and a NOTICE entry.

### Hooks the host needs

| Need | Compose overrides or uses | First screen |
|---|---|---|
| Draw | `dispatchDraw`, `RenderNode` per layer | Yes |
| Touch, mouse, stylus | `dispatchTouchEvent`, `dispatchGenericMotionEvent`, `onResolvePointerIcon` | Yes |
| Keys and Back | `dispatchKeyEvent`, `dispatchKeyEventPreIme` | Yes |
| Focus | `onFocusChanged`, `focusSearch`, `getFocusedRect`, `addFocusables` | Yes |
| Keyboard input | `onCheckIsTextEditor`, `onCreateInputConnection`, `CursorAnchorInfo` | Yes |
| TalkBack | Accessibility delegate with a node provider, `dispatchHoverEvent` | Yes |
| Insets, theme, density | Window insets, `onConfigurationChanged`, `onRtlPropertiesChanged` | Yes |
| Lifecycle, saved state | View-tree owners | Yes |
| Selection menu | Floating `ActionMode` | Then |
| Autofill | `onProvideAutofillVirtualStructure`, `autofill` | Then |
| Native views | `AndroidViewsHandler`, `AndroidViewHolder` | Then |
| Scroll hints for the system | `canScrollVertically`, `canScrollHorizontally` | Then |
| Stylus handwriting, scroll capture, translation | Various | Later |

### Use the real Android parts
Haptics, clipboard, share sheet, date and permission dialogs, `Magnifier`, `ActionMode`, autofill, photo picker, dynamic colour
from the wallpaper, system fonts and text shaping. Draw only the components themselves, in Material 3.

### Trial: a native view between our own drawing
How Compose does it, confirmed in the source:
- `AndroidViewsHandler` holds the native views. Its `dispatchDraw` is empty, so Android never draws them by itself.
- The view's layout node calls `holder.draw(canvas)` from its own draw step, at its place in the order.
- `AndroidViewHolder.onDescendantInvalidated` re-records that node's layer when the view changes. An invalidation during drawing
  is put off to the next frame.
- The handler ignores touch. Pointer input goes through our hit test, then `pointerInteropFilter` hands events to the view and
  sends `ACTION_CANCEL` when a Compose gesture takes over.

The trial passes when, with our render nodes recorded from the Swift buffer:
1. A button we draw is on top of an `EditText`, and content we draw is visible behind a see-through native view.
2. The `EditText` cursor blinks and a `WebView` scrolls without our content changing.
3. A tap on our button never reaches the view below it.
4. A parent layer with alpha, rotation and a rounded clip also applies to the native view.
5. Scrolling the native view inside our list shows no drift at 120 Hz.
6. TalkBack goes from our content into the native view and out again in the right order.

The buffer replay needs a "draw native view" command, since the view must be drawn during that layer's recording.

**Result (2026-12-22): passed** on an Android 15 emulator at 60 Hz. Code and checks: `Platforms/Android/ViewTrial`, run `run.sh`.
Swift wrote the frame straight into a direct buffer through JNI; no C or generated code was needed.

What it changed in the design:
- **Give every native view its own `RenderNode`.** A `WebView` redraws whenever it moves. Drawn straight into our list's layer, as
  Compose does, it made that layer record again on every scroll frame (37 of 37). With its own node: 0 of our layers.
- A native view that changes needs neither Swift nor our layers, only its own node and a new frame.
- Swift's dynamic library needs `libc++_shared.so` in the APK. The release library with the standard library inside is 8.4 MB
  before stripping and compression.

Still open: 120 Hz and frame timing on a real phone, API 29, `SurfaceView` and `TextureView`, nested scrolling, keyboard focus
across the boundary, and a person using TalkBack. The accessibility check read the tree order, not TalkBack itself.

## 5. Linux desktops: GNOME, KDE Plasma, COSMIC, Cinnamon

### Approach
There is no single Linux look, and GTK, Qt and libcosmic widgets can't be mixed into one window with our drawing. So:
1. **Follow the desktop everywhere** (all apps get this): light or dark, accent colour, contrast, fonts, text scale, cursor, window
   buttons, native file dialogs.
2. **Material 3 as the default components**, coloured from the desktop's accent.
3. **Optional looks**, one per desktop, as themes over the same component behaviour: `Adwaita`, `Breeze`, `Cosmic`, `MintY`. An app
   picks one look, or `automatic` to match the running desktop.

Each look sets colours, shapes, spacing, type and motion for the same components, plus its own title bar. It does not
fork component behaviour.

### What each desktop gives us

| | GNOME | KDE Plasma | COSMIC | Cinnamon |
|---|---|---|---|---|
| Look | Adwaita | Breeze | COSMIC | Mint-Y |
| Light/dark from the settings portal | Yes | Yes | Yes | Yes |
| Accent from the settings portal | Yes | Yes | Yes | Yes |
| High contrast from the settings portal | Yes | Not checked | Yes | Yes |
| Fuller theme data | Named colours in libadwaita | `kdeglobals` colour groups | `com.system76.CosmicTheme` settings | GTK theme and Cinnamon settings |
| Window frame on Wayland | Drawn by the app | Drawn by KWin | Not checked | Not checked |
| Reference toolkit licence | LGPL 2.1+ | LGPL 2+ (Breeze colours) | MPL 2.0 | Not checked |

"Yes" was read in each portal backend's source. Detect the desktop with `XDG_CURRENT_DESKTOP`, but take settings from the portal
first and desktop files second.

### Free desktop services to use

| Need | Service |
|---|---|
| Colour scheme, accent, contrast, live changes | `org.freedesktop.portal.Settings` |
| Open and save dialogs | FileChooser portal: the desktop's own dialog |
| Open links, notifications, screenshots, background | The matching portals |
| Screen reader | AT-SPI2 through AccessKit |
| Input methods (IBus, Fcitx) | SDL3 text input |
| Window frame | SDL3: xdg-decoration, or libdecor where the desktop doesn't draw frames |
| Icons, app menu entry | Icon theme and desktop entry specifications |
| Fonts | Fontconfig |

Portals also make the app work inside Flatpak without extra code.

### Rules
- Measure looks from the real desktops, as with iOS. Don't copy stylesheets, icons or code from the toolkits without checking
  their licence first; reimplement.
- Test Wayland first, X11 second. Test each desktop in its own session, not under another one.

### Check
Switch dark mode and accent in each desktop's settings: the app follows without a restart. Open a file with the native
dialog. Compare one settings page and one list page with a native app, side by side.

## 6. Windows: the WinUI 3 look

Same approach as Linux: follow the system everywhere, Material 3 as the shared default, and a `Fluent` look that `automatic`
picks on Windows.

- **Source:** `microsoft/microsoft-ui-xaml` and `microsoft/WinUI-Gallery` are both MIT. The values are in the
  `controls/dev/**/*_themeresources.xaml` files, so colours, sizes, states and motion are ported from source, with the MIT notice
  kept. WinUI Gallery is the side-by-side reference app.
- **Ours, not hosted:** we draw the controls. WinUI's own controls are not embedded.
- **Icons:** Fluent UI System Icons (MIT). Use Segoe UI and Segoe Fluent Icons only when Windows already has them; check
  their terms before ever bundling them.
- **First controls:** Button, ToggleSwitch, CheckBox, RadioButton, Slider, TextBox, ComboBox, NavigationView, CommandBar,
  ContentDialog, menus and tooltips.

| Need | Windows API |
|---|---|
| Mica and Mica Alt | `DwmSetWindowAttribute` with `DWMWA_SYSTEMBACKDROP_TYPE`; needs a transparent area in our surface **(verify)** |
| Acrylic inside the window | Our own blur, from the backdrop pass the Skia backend needs anyway |
| Title bar | Client area extended into the frame, our own caption buttons |
| Snap layouts | Return `HTMAXBUTTON` from `WM_NCHITTEST` over our maximize button |
| Light/dark, accent, contrast themes, text scale | Windows UI settings, updated live |
| File dialogs, notifications, clipboard | The system's own |
| Accessibility, IME | Sections 1 and 2 |

High contrast themes replace the whole palette with the user's system colours. The look must support this from the start.

### Check
One settings page and one form next to WinUI Gallery: light, dark, a contrast theme, 100% and 150% scale. The snap layout menu
appears over the maximize button. Narrator reads both pages.

## Order
1. With the drawing interfaces: define the protocols above and put the existing iOS code behind them.
2. Shared selection and semantics tests pass on Linux without a window.
3. Android: run the native view trial early, because it shapes the draw buffer. Accessibility and text input come with the first
   screen, not after it; then selection; then native views.
4. Linux: desktop settings, mouse selection, clipboard and IME with the window; then AccessKit; then the four looks; native views
   last.
5. Windows follows Linux: window and system settings, then text and accessibility, then the Fluent look.

## A top bar of the app's own on the Mac

`NavigationStack`, `TabView` and `NavigationSplitView` share the window's title bar by themselves. An app that draws its own bar there says so, or the
title bar takes every click:

```swift
MacTitlebar()
Row(Modifier.fillMaxWidth().height(52).padding(start: macWindowButtons)) { /* tabs, buttons */ }
```

Controls up to 50 points high get their clicks. A press beside them moves the window.
