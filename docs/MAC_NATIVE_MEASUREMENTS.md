# macOS native control measurements

macOS 26.5.2 (25F84), Apple silicon, measured 2026-12-22. System settings at the time (read only): Dark appearance,
default accent (`AppleAccentColor` unset, controlAccentColor 0,122,255), overlay scrollers, Increase Contrast off,
Reduce Transparency off. All values are points unless marked; colours are sRGB 0-255.

## How it was measured

Programs in `Tools/MacNative/` (compile line at the top of each). Native SwiftUI controls are hosted in an
`NSHostingView` inside a window far off screen; the app is `.accessory` and never activated. Pictures are 2x
bitmaps from `cacheDisplay`; sizes are `fittingSize` or AppKit frames; shapes and colours are read from pixels.

- **"Active" means simulated key.** The window subclass overrides `isKeyWindow` / key appearance and
  `controlActiveState`. The same code with these off draws the gray inactive look. It has not been checked
  against a really focused window.
- **Radius** comes from a diagonal probe; on shapes with a known radius it read 3.4 for 4, 6.8 for 6, 8.5 for 8,
  11.9 for 12. Values below are corrected to the nearest of those.
- Some AppKit-drawn blue fills read 0,119,249 and SwiftUI-drawn ones 0,122,255. Both are the accent; the gap is
  probably the capture's colour conversion (not proven).
- Pressed: AppKit buttons via `highlight(true)`; SwiftUI-drawn ones via `mouseDown` sent to our own window.

## On screen, in a truly active window

`Tools/MacNative/live.sh OUTDIR` shows a real, active window on the built-in display while nobody uses the Mac and
photographs it. Colours in these pictures are in the display's profile (the accent reads 52,120,246), so use them
for shapes and proportions, not as sRGB values.

- The simulated "active" look used below is right: accent fills on prominent buttons, checkbox, switch, slider and
  segments in the active window, gray in an inactive one.
- **Destructive buttons really are plain gray with a black label**, active or not.
- **Glass buttons** (`.glass`, `.glassProminent`) keep the small rounded shape of bordered buttons (24 high), not a
  capsule, with a soft shadow around them. In an inactive window both turn into the same pale fill with a faded label.
- **`glassEffect()`** is a capsule: nearly white over the backdrop in light, with a bright rim and a wide soft shadow.
  `.clear` lets the backdrop through almost unchanged, with a rim; its label turns white in dark.
- **Menu:** glass, items 24 high, the highlighted item is an accent fill with its own rounded corners inset 5 from the
  menu's edge, shortcuts right-aligned; standard Copy and Paste items get an icon automatically.
- **Sheet:** centred over the window, not attached to the title bar; large continuous corners; content hugs its
  size. The window behind is covered with 20 % black in light and about 25 % in dark. The window's controls look inactive.
- **Popover:** arrow with rounded joints, large corners; in dark a light rim.
- **Hover is still not measured.** The pointer was placed on every control, but the check element that must react
  did not, so no hover event arrived. Real pointer events need the Accessibility permission.

## Buttons

Size by control size (label "Button"; "h-pad" = width minus the plain-text width of the same size).

| control size | bordered / prominent / default w x h | h-pad per side | corner radius | label | borderless / plain / link | NSButton |
|---|---|---|---|---|---|---|
| mini | 46 x 13 | 8 | ~4 | 9 regular | 30 x 11 | 46 x 16 |
| small | 55 x 20 | 10 | ~5 | 11 regular | 35 x 14 | 55 x 20 |
| regular | 65 x 24 | 12 | ~6 | 13 regular | 41 x 16 | 65 x 24 |
| large | 69 x 28 | 14 | capsule (14) | 13 regular | 41 x 16 | 69 x 28 |
| extraLarge | 77 x 36 | 18 | capsule (18) | 13 regular | 41 x 16 | 77 x 36 |

`.automatic` is the same as `.bordered`. Borderless, plain and link stop growing at regular.

Regular size, on the window background (light 255, dark 30), fill / label:

| style | state | light | dark |
|---|---|---|---|
| bordered | normal | 235 / 36 | 48 / 223 |
| bordered | pressed | 212 / 32 | 68 / 226 |
| bordered | disabled | 245 / 182 | 38 / 92 |
| bordered | inactive window | same as normal | same as normal |
| borderedProminent, default (Return) | normal | 0,122,255 / 255 | 0,122,255 / 255 |
| | pressed | 0,110,230 | 25,135,255 |
| | disabled | 146,198,255 / 201,227,255 | 17,68,126 / 136,162,191 |
| | **inactive window** | 235 / 36 (same as bordered) | 48 / 223 |
| borderless | normal / pressed / disabled (label) | 127 / 38 / 191 | 154 / 221 / 86 |
| plain | normal / pressed / disabled (label) | 39 / 93 / 147 | 221 / 173 / 125 |
| link | normal / pressed / disabled (label) | 0,104,218 / 0,76,181 / 127,179,236 | 65,156,255 / 111,202,255 / 48,93,143 |

- **Destructive role** changed nothing visible in bordered, prominent or borderless (no red), and the bordered and
  prominent ones showed no pressed change either (measured twice). The second point is surprising: verify on screen.
- `.glass` draws only its label off screen and `.glassProminent` draws nothing: not measurable.

## Toggles, pickers, stepper, menu

Intrinsic sizes (mini / small / regular / large / extraLarge), label "Label" or "Pick":

| control | mini | small | regular | large | XL |
|---|---|---|---|---|---|
| checkbox + label (default Toggle) | 37x12 | 47x15 | 54x17 | 56x18 | 56x18 |
| switch track (labels hidden) | 36x16 | 44x20 | 54x24 | 64x28 | 80x36 |
| switch knob (pill) | 21x13 | 26x16 | 32x20 | 38x24 | 47x30 |
| toggle button style | 40x13 | 49x20 | 57x24 | 61x28 | 69x36 |
| pop-up picker (automatic = menu) | 84x16 | 96x20 | 107x24 | 115x28 | 129x36 |
| segmented (3 segments) | 157x16 | 184x20 | 205x24 | 217x28 | 241x36 |
| radio group / inline (3 rows) | 66x48 | 80x55 | 91x62 | 93x66 | 93x66 |
| menu button | 57x16 | 69x20 | 82x24 | 90x28 | 104x36 |
| stepper + label | 54x20 | 58x22 | 61x26 | 64x30 | 71x38 |

The fitting size of a labelled switch stayed 95x24 at every control size; the hosted track does change.
`NSSwitch` reports 54x24 for mini, small and regular.

- **Checkbox:** 16x16 box, radius ~5; checkbox+"Label" is 54 wide (text 33), so box-to-label gap 5.
- **Radio:** 16x16 circle; rows 22 apart. `.inline` renders exactly like `.radioGroup`.
- **Switch:** track 54x24 capsule, knob 32x20 inset 2; label-to-track gap 8 (95 = 33 + 8 + 54). Label is leading.
- **Segmented:** 24 high, radius ~6, 1 pt dividers between unselected segments, selected segment accent filled.
- **Pop-up:** 24 high, radius ~6, up/down chevrons at the trailing edge. Menu button: single down chevron.
- **Stepper:** 20x26 vertical pair, radius ~10, horizontal divider.

| part | state | light | dark |
|---|---|---|---|
| checkbox / radio on | active | 0,119,249, white mark | 6,125,255, white mark |
| | inactive window | 219-222, mark 33 | 59-62, mark 225 |
| | disabled | 143,194,251, mark 199,225,253 | 21,73,129, mark 138,164,192 |
| checkbox / radio off | active | 230-232 | 50 |
| | disabled | 243 | 41 |
| switch on track | active / inactive / disabled | 5,121,249 / 222 / 149,197,251 | 7,124,251 / 59 / 22,70,124 |
| switch off track | active / disabled | 228 / 240 | 49 / 40 |
| switch knob | on, active / off | 255 / 252 | 216,235,255 / 223 |
| segmented track | | 235 | (see contact sheet) |
| segmented selected | active / inactive / disabled | 0,119,249 / 205 / 131,183,239 | 6,125,255 / 74 / 31,82,140 |
| pop-up and menu button | normal / disabled | 235 / 245 | 48 / 38 |
| stepper | fill, divider / disabled | 235, 217 / 245, 227 | 48, 63 / 38, 54 |

Pop-ups, menu buttons and bordered buttons look the same active and inactive. Accent fills all turn gray.

## Slider, text input, date, colour

| control | mini | small | regular | large | XL |
|---|---|---|---|---|---|
| slider height (ticked: 16/18/16/20/20) | 12 | 14 | 16 | 20 | 20 |
| TextField rounded/square/automatic | 19 | 21 | 24 | 24 | 24 |
| TextField plain | 11 | 13 | 16 | 16 | 16 |
| SecureField | 19 | 22 | 24 | 24 | 24 |
| NSSearchField | 16 | 20 | 24 | 28 | 36 |
| DatePicker compact (with label) | 153x20 | 177x20 | 197x22 | 200x26 | 207x34 |
| DatePicker field | 95x16 | 105x19 | 115x21 | 115x21 | 115x21 |
| DatePicker stepperField | 106x20 | 120x20 | 132x22 | 135x26 | 142x34 |
| DatePicker graphical | 139x148 | same | same | same | same |
| ColorPicker (label "Color") | 73x16 | 81x20 | 89x24 | 97x28 | 113x36 |

- **Slider:** track 6 high, knob a white 20x16 pill. Filled part 4,120,248 (dark 8,123,251), rest 228 (dark 49).
  Inactive: filled part gray. Disabled: no fill colour. With `step:` small dots sit below the track.
- **Text field:** 13 regular; fill = window background (255 / 30); 1 pt border drawn outside the frame, 232
  (dark 39); outer radius ~8; text label frame inset 4. `roundedBorder`, `squareBorder` and automatic are identical.
  Selection highlight uses selectedTextBackgroundColor.
- **Search field:** 24 high capsule, border 232 (dark 49), magnifier and placeholder 128 (dark 154).
- **TextEditor:** no border or inset of its own.
- **DatePicker compact:** a field with a stepper beside it; it does not open a calendar button.
- **Graphical:** 139x148 month grid; the selected day is a gray rounded square in this off-screen capture.
- **Colour well:** 48x24 capsule with a ~4 pt gray ring (232, dark 50). Unchanged in inactive windows.

## Progress, gauge, containers, text

| control | measured |
|---|---|
| ProgressView linear | 20 high frame (12 mini/small), bar 8, radius ~4; fill 0,122,255, rest 240 (dark 48); inactive fill gray; disabled keeps accent |
| spinner, indeterminate | 8 spokes (the picture shows 8, not 12); 10 / 16 / 32 / 32 / 32 by control size |
| spinner, determinate | 16 (mini, small) or 32; ring ~4.5 wide, accent arc, track 242 (dark 53) |
| Gauge linearCapacity | 16 high, radius ~2, green 52,199,89 (dark 48,209,88), rest 237 (dark 53); no inactive change. Automatic adds the label above (41 high) |
| Gauge accessoryCircularCapacity | 58x58 |
| Label | "star + Label" 58x17 regular |
| LabeledContent | 16 high, label and value right-grouped, value in the primary colour outside a Form |
| GroupBox | fill 248 (dark 37), radius ~12, no border; small title above, inset from the box; content padding ~5 |
| DisclosureGroup | 24 high closed (19 mini, 22 small), 40 open with one child; 7.5x9 gray chevron before the label |
| Divider | 1 pt, 230 (dark 52) |
| Link | 13 regular, 0,104,218 (dark 65,156,255), no underline, 52x16 for "Link text" |
| default spacing | VStack of two texts 0 (32 = 2 x 16); HStack of two shapes 8; `.padding()` 16 |

## Lists, table, form

| style | row height | selection | notes |
|---|---|---|---|
| automatic = inset | 24 (first row under a header 28) | rounded, radius ~8, inset 10 each side | content cell at x 16; separators 1 pt 230, inset 16 |
| plain | 24 | full width, square | cell x 8 |
| bordered | 24 | full width, square | 1 pt border 192 (dark 86); cell x 7 |
| sidebar | **32** (header row 19) | rounded, radius ~8, inset 10 | no separators; background 228 (dark 58), inactive 240 (40) |
| inset alternating | 24 | rounded | alternate rows 244,245,245 (dark 41), stripes continue below the last row |
| Table | 24, header 28 | rounded | alternating rows on by default |

- Selection colour: active 0,100,225 (dark 0,89,209) with white text; inactive window 220 (dark 70), normal text.
- Sidebar in an inactive window also fades all row text to gray.
- Section header: 11 semibold, 128 gray (sidebar 164). Table header text is regular, primary colour.
- **Form columns:** labels right-aligned in a leading column, controls left-aligned; rows Name field 24, checkbox
  16, pop-up 24 with about 6-7 between them.
- **Form grouped:** box inset 20 from the sides, fill 247-248 (dark 37), radius ~12; rows 36 with 1 pt dividers
  235; header 13 semibold; values right-aligned, gray for LabeledContent; **switches are mini (36x16)**.

## Window chrome

| item | measured |
|---|---|
| title bar, no toolbar | 32 |
| toolbar unified / automatic (NSWindow) | 66 |
| toolbar unifiedCompact | 40 |
| toolbar expanded | 83 (NSTitlebarContainerView); 68 from contentLayoutRect in a second run |
| toolbar preference | 88 |
| SwiftUI NavigationSplitView window toolbar | 52 (differs from the NSWindow case; cause not known) |
| traffic lights | 14 diameter, 23 pitch; inset 9 (no toolbar), 19 (unified), 12-13 (compact) |
| toolbar item glass platter | unified 36 high (42 wide for one icon), compact 24, expanded 28 |
| SwiftUI toolbar buttons | 36x36 each, grouped in one 36-high platter |
| sidebar column | 148 wide by default here; floating panel 140 wide inset 8 (left, top, bottom); rows 32, cell inset 16 |
| TabView | a regular 24-high segmented control centred on the top edge of a rounded box filled 244 |
| NSAlert (1-2 buttons) | 260x202; icon 64 at 20,20; title 13 bold, body 13 regular, **left aligned**; buttons 28 high, two side by side 110 wide, gap 8, margin 16; default on the right |
| NSAlert (3 buttons) | 260x270, buttons stacked, 228 wide, 34 pitch |
| menu | item 24, separator 11, section header 24, 5 top and bottom; font 13; min width about 69-71 |
| menu bar thickness | 22 |

## State behaviour

- **Inactive window:** accent fills (prominent and default buttons, checkbox, radio, switch, slider, progress,
  segmented selection, list selection) turn gray. Bordered buttons, pop-ups, fields, links, gauges do not change.
- **Pressed:** fills shift about 20-25 levels darker in light, lighter in dark; no scale change seen.
- **Disabled:** accent fills at about 43% opacity; bordered fill half as strong; label about 25% opacity.
- **Focus ring:** AppKit's ring drawing (`NSFocusRingPlacement`) gives a 3.5 pt ring outside the shape's edge
  (box grows 3 on each side), colour keyboardFocusIndicatorColor (0,103,244 / 26,169,255 at 50%); the radius
  follows the shape. This is the classic drawing path; the live macOS 26 ring view did not render off screen.
- **Scrollers:** width 17 for both styles (small: 13 legacy, 15 overlay). Legacy takes 17 of content width
  (200 to 183); overlay takes none. Knob 11 wide (legacy), 6 wide (overlay). Vertical elasticity on.

## Text styles (`NSFont.preferredFont`)

| style | size | weight | line height |
|---|---|---|---|
| largeTitle | 26 | regular | 32 |
| title1 | 22 | regular | 26 |
| title2 | 17 | regular | 22 |
| title3 | 15 | regular | 20 |
| headline | 13 | bold (weight trait 0.40) | 16 |
| body | 13 | regular | 16 |
| callout | 12 | regular | 15 |
| subheadline | 11 | regular | 14 |
| footnote, caption1 | 10 | regular | 13 |
| caption2 | 10 | medium | 13 |

System font by control size: mini 9, small 11, regular/large/extraLarge 13.

## Semantic colours

The two high-contrast columns returned the normal values: they need the system setting, so ignore them.

| colour | light | dark | light HC | dark HC |
|---|---|---|---|---|
| labelColor | 0,0,0 a0.847 | 255,255,255 a0.847 | 0,0,0 a0.847 | 255,255,255 a0.847 |
| secondaryLabelColor | 0,0,0 a0.498 | 255,255,255 a0.549 | 0,0,0 a0.498 | 255,255,255 a0.549 |
| tertiaryLabelColor | 0,0,0 a0.259 | 255,255,255 a0.247 | 0,0,0 a0.259 | 255,255,255 a0.247 |
| quaternaryLabelColor | 0,0,0 a0.098 | 255,255,255 a0.098 | 0,0,0 a0.098 | 255,255,255 a0.098 |
| quinaryLabel | 0,0,0 a0.047 | 255,255,255 a0.047 | 0,0,0 a0.047 | 255,255,255 a0.047 |
| textColor | 0,0,0 a1.000 | 255,255,255 a1.000 | 0,0,0 a1.000 | 255,255,255 a1.000 |
| placeholderTextColor | 0,0,0 a0.498 | 255,255,255 a0.549 | 0,0,0 a0.498 | 255,255,255 a0.549 |
| selectedTextColor | 0,0,0 a1.000 | 255,255,255 a1.000 | 0,0,0 a1.000 | 255,255,255 a1.000 |
| textBackgroundColor | 255,255,255 a1.000 | 30,30,30 a1.000 | 255,255,255 a1.000 | 30,30,30 a1.000 |
| selectedTextBackgroundColor | 179,215,255 a1.000 | 63,99,139 a1.000 | 179,215,255 a1.000 | 63,99,139 a1.000 |
| keyboardFocusIndicatorColor | 0,103,244 a0.498 | 26,169,255 a0.498 | 0,103,244 a0.498 | 26,169,255 a0.498 |
| controlAccentColor | 0,122,255 a1.000 | 0,122,255 a1.000 | 0,122,255 a1.000 | 0,122,255 a1.000 |
| controlColor | 255,255,255 a1.000 | 255,255,255 a0.247 | 255,255,255 a1.000 | 255,255,255 a0.247 |
| controlTextColor | 0,0,0 a0.847 | 255,255,255 a0.847 | 0,0,0 a0.847 | 255,255,255 a0.847 |
| disabledControlTextColor | 0,0,0 a0.247 | 255,255,255 a0.247 | 0,0,0 a0.247 | 255,255,255 a0.247 |
| controlBackgroundColor | 255,255,255 a1.000 | 30,30,30 a1.000 | 255,255,255 a1.000 | 30,30,30 a1.000 |
| windowBackgroundColor | 255,255,255 a1.000 | 30,30,30 a1.000 | 255,255,255 a1.000 | 30,30,30 a1.000 |
| underPageBackgroundColor | 150,150,150 a0.898 | 40,40,40 a1.000 | 150,150,150 a0.898 | 40,40,40 a1.000 |
| windowFrameTextColor | 0,0,0 a0.847 | 255,255,255 a0.847 | 0,0,0 a0.847 | 255,255,255 a0.847 |
| selectedContentBackgroundColor | 0,100,225 a1.000 | 0,89,209 a1.000 | 0,100,225 a1.000 | 0,89,209 a1.000 |
| unemphasizedSelectedContentBackgroundColor | 220,220,220 a1.000 | 70,70,70 a1.000 | 220,220,220 a1.000 | 70,70,70 a1.000 |
| selectedControlColor | 179,215,255 a1.000 | 63,99,139 a1.000 | 179,215,255 a1.000 | 63,99,139 a1.000 |
| selectedControlTextColor | 0,0,0 a0.847 | 255,255,255 a0.847 | 0,0,0 a0.847 | 255,255,255 a0.847 |
| alternateSelectedControlTextColor | 255,255,255 a1.000 | 255,255,255 a1.000 | 255,255,255 a1.000 | 255,255,255 a1.000 |
| unemphasizedSelectedTextBackgroundColor | 220,220,220 a1.000 | 70,70,70 a1.000 | 220,220,220 a1.000 | 70,70,70 a1.000 |
| findHighlightColor | 255,255,0 a1.000 | 255,255,0 a1.000 | 255,255,0 a1.000 | 255,255,0 a1.000 |
| separatorColor | 0,0,0 a0.098 | 255,255,255 a0.098 | 0,0,0 a0.098 | 255,255,255 a0.098 |
| gridColor | 230,230,230 a1.000 | 26,26,26 a1.000 | 230,230,230 a1.000 | 26,26,26 a1.000 |
| headerTextColor | 0,0,0 a0.847 | 255,255,255 a1.000 | 0,0,0 a0.847 | 255,255,255 a1.000 |
| linkColor | 0,104,218 a1.000 | 65,156,255 a1.000 | 0,104,218 a1.000 | 65,156,255 a1.000 |
| systemFill | 0,0,0 a0.098 | 255,255,255 a0.098 | 0,0,0 a0.098 | 255,255,255 a0.098 |
| secondarySystemFill | 0,0,0 a0.078 | 255,255,255 a0.078 | 0,0,0 a0.078 | 255,255,255 a0.078 |
| tertiarySystemFill | 0,0,0 a0.047 | 255,255,255 a0.047 | 0,0,0 a0.047 | 255,255,255 a0.047 |
| quaternarySystemFill | 0,0,0 a0.027 | 255,255,255 a0.027 | 0,0,0 a0.027 | 255,255,255 a0.027 |
| quinarySystemFill | 0,0,0 a0.008 | 255,255,255 a0.008 | 0,0,0 a0.008 | 255,255,255 a0.008 |
| systemRed | 255,56,60 a1.000 | 255,66,69 a1.000 | 255,56,60 a1.000 | 255,66,69 a1.000 |
| systemOrange | 255,141,40 a1.000 | 255,146,48 a1.000 | 255,141,40 a1.000 | 255,146,48 a1.000 |
| systemYellow | 255,204,0 a1.000 | 255,214,0 a1.000 | 255,204,0 a1.000 | 255,214,0 a1.000 |
| systemGreen | 52,199,89 a1.000 | 48,209,88 a1.000 | 52,199,89 a1.000 | 48,209,88 a1.000 |
| systemMint | 0,200,179 a1.000 | 0,218,195 a1.000 | 0,200,179 a1.000 | 0,218,195 a1.000 |
| systemTeal | 0,195,208 a1.000 | 0,210,224 a1.000 | 0,195,208 a1.000 | 0,210,224 a1.000 |
| systemCyan | 0,192,232 a1.000 | 60,211,254 a1.000 | 0,192,232 a1.000 | 60,211,254 a1.000 |
| systemBlue | 0,136,255 a1.000 | 0,145,255 a1.000 | 0,136,255 a1.000 | 0,145,255 a1.000 |
| systemIndigo | 97,85,245 a1.000 | 109,124,255 a1.000 | 97,85,245 a1.000 | 109,124,255 a1.000 |
| systemPurple | 203,48,224 a1.000 | 219,52,242 a1.000 | 203,48,224 a1.000 | 219,52,242 a1.000 |
| systemPink | 255,45,85 a1.000 | 255,55,95 a1.000 | 255,45,85 a1.000 | 255,55,95 a1.000 |
| systemBrown | 172,127,94 a1.000 | 183,138,102 a1.000 | 172,127,94 a1.000 | 183,138,102 a1.000 |
| systemGray | 142,142,147 a1.000 | 152,152,157 a1.000 | 142,142,147 a1.000 | 152,152,157 a1.000 |
| alternatingContentBackground[0] | 255,255,255 a1.000 | 30,30,30 a1.000 | 255,255,255 a1.000 | 30,30,30 a1.000 |
| alternatingContentBackground[1] | 244,245,245 a1.000 | 255,255,255 a0.047 | 244,245,245 a1.000 | 255,255,255 a0.047 |

## Not measured

| item | reason |
|---|---|
| Hover (all controls) | synthetic enter/move events did not reach SwiftUI: a positive control with `.onHover` stayed unchanged. "No change" in any raw output means nothing |
| Liquid Glass (.glass, .glassProminent, sidebar and toolbar material) | draws blank or flat with cacheDisplay; only geometry is given |
| Vibrancy / materials colours | same |
| High contrast | the window appearance alone changed nothing; needs the system setting, which was not touched |
| Live focus ring, its animation and offset | separate ring view does not render off screen |
| Keyboard navigation (Tab order, Space, Esc, type select) | full keyboard access is a system setting; not exercised |
| Sheet, popover, context menu, open menu look | would have to be shown on screen |
| Tooltips, cursor shapes | need a real pointer |
| Animations and timing | still pictures only |
| Scroller knob and track colours | layer drawn; not in the capture |
| Other accent colours, Graphite, sidebar icon size | system settings |
| Combo box, level/rating indicator, circular slider, help button, outline/column views, token field | not in this pass |

## Held and dragged, on screen (2026-12-22, macOS 26.5, AppKit in our own window)

- **NSSwitch held:** the knob turns to clear glass, 32x20 becomes 50x30 about the same middle, the track 0.7 as high inside. Same shape while it moves. A click on the track beside the knob switches it.
- **NSSlider held:** 20x16 becomes 25x20 glass, the track unchanged inside.
- **NSSegmentedControl:** no glass, nothing slides. The pressed segment is lighter (dark, inactive window: 74 selected, 90 pressed, 86 another one under the pointer); the selection changes when the button is let go.
- **Glass button:** dark body 27 on a window of 30, light 253; prominent is the accent itself; shadow half of the iPhone's.
- **Text field:** dark fill 38 on 30 without a line, light a 243 line; both reach 1 pt past the 24 pt.
- **Text:** letters are widened by font smoothing, white ones by a seventh more than black ones at 13 pt (`GlyphAtlas.thickensLightText`).
- SwiftUI in a Catalyst app is the iPad's, so only AppKit controls (`MacTestApp/AppKitPage`) are a Mac reference there.

## Sheet motion (2026-12-23, `Tools/MacNative/SheetMotion.swift`)
Opening: 0.25 s, 32 pt down on an ease-in-out curve; opacity rises evenly and is full after 0.135 s. Closing: 0.25 s, 32 pt up, opacity falls evenly to nothing. No scaling.

## macOS 27.3.1 against the numbers above (2026-12-24)

The same programs, run again after the system update. Everything above without a line here came out the same as far as compared: sizes, text styles, menus, title bars,
toolbars, focus ring, scrollers, lists. Programs marked as built with the macOS 26 and with the macOS 27 SDK gave the same numbers
(`vtool -set-build-version macos 26.0 27.0 -replace`, then `codesign -f -s -`), so the look comes from the system, not from the SDK.
The library draws both: `MacDesign.macOS26` and `.macOS27`, chosen by the system or with `LocalMacDesign`.

| what | macOS 26.5 | macOS 27.3 light | macOS 27.3 dark | in the library |
|---|---|---|---|---|
| separatorColor | 0.098 | 0.100 | 0.120 | yes |
| underPageBackgroundColor (light) | 150 a0.898 | 246,246,246 | | not used |
| prominent button, disabled: fill / label | 146,198,255 / 201,227,255 | 79,163,255 / 167,209,255 (accent at about 70 %, was 43 %) | | yes |
| default (Return) button, disabled | accent | a plain disabled button: 245 / 182 | 38 / 92 | alerts have no disabled buttons |
| toggle button on, disabled | | 75,157,247 | 17,99,189 | |
| checkbox, radio on, disabled: fill / mark | 143,194,251 / 199,225,253 | **236 / 175, no accent** | 46 / 98 | yes |
| switch on, disabled | 149,197,251 | 75,157,247 | 17,99,189 | yes |
| segment selected, disabled | 131,183,239 | 69,151,241 | 22,105,194 | yes |
| slider, disabled: filled part / rest | no fill colour | 239 / 228 | 62 / 50 | yes |
| NSAlert text and icon | left, icon at 20,20 | **centred**, icon at 98,20; same window and button sizes | the same | text yes; ours has no icon |
| sidebar of a split view | glass panel inset 8, 140 of 148 wide | **up to the window's edges**, 148 wide, a 0.5 pt line; its button a glass circle in the middle at 122,26 | the same | yes, on a plain ground (AppKit shows the page's colours through it) |

**Liquid Glass slider** (System Settings › Appearance): AppKit keeps it as the number `NSGlassTintAmount`, 0 (clear) to 1 (tinted), in the defaults all apps share.
There is no public API in the SDK of Xcode 26.5. `LiquidGlassSetting.swift` reads it. How AppKit's glass looks at each position: `Tools/MacNative/LiveGlass.swift`.

Measured on screen, middle of a 110 x 60 piece of regular glass (0-255, screen profile), at the slider's positions:

| over | light 0 | 1/4 | 1/2 | 3/4 | 1 | dark 0 | 1/4 | 3/4 | 1 |
|---|---|---|---|---|---|---|---|---|---|
| white | 253 | 253 | 254 | 254 | 254 | 185 | 185 | 143 | 108 |
| gray 128 | 180 | 188 | 195 | 206 | 218 | 134 | 134 | 105 | 83 |
| black | 102 | 117 | 133 | 156 | 179 | 32 | 32 | 28 | 32 |

`.clear` glass, the sidebar and the title bar do not follow the slider; glass buttons, toolbar items and tinted glass do.

**Glass since macOS 27** (`Tools/MacNative/LivePress.swift`, on screen, slider at 0.80; in the library `GlassSpec.macOS27`). Buttons, toolbar items and menus are the same material:
- Body on a dark window of 31,32,38: 49 (toolbar 53 on 40), so lighter than the window; on white 249 to 251. Middle tones are lifted in dark mode: `x (1.667 - 0.667 x)`, then the veil
  of the table above. Colours come out 1.8 times stronger.
- Light on the upper and lower edge only: 104, 80, 60, 57, 56, 54 … on a body of 49, by half points from the edge. About a third of it 33 degrees round the corner, none at the sides.
- Outside it a dark hairline of half a point: at the sides black at 69 % (dark) or 26 % (light), at the top none or 8 %. Shadow: 3 of 255 right below, gone after 10 pt.
- Labels plain white or black.

**A press** (60 frames a second):
- In the window (`.rounded`, `.glass`, SwiftUI's `.glass`): the veil of 10 % comes and goes at once. No light, no growth, also while the pointer moves.
- In a toolbar: the same veil on the button, and besides the whole piece of glass, with all buttons on it, grows by 3 pt (36 to 39; a group 113 wide by 2 to 3) in 0.13 s. A light goes on under
  the pointer: 28 of 255 there, 23 at 23 pt, 16 at 45 pt, 9 far away, added to what is there in both modes. It follows the pointer, also over disabled buttons, and fades over 0.5 s after the
  release (44 % left after 0.2 s, 20 % after 0.35 s); the size is back after 0.15 s. In light mode the neighbouring pieces lean toward each other (not in the library).

**Fields:** dark 23,23,24 with a line of white at 5 % outside the 24 pt; light white with black at 8 %. Search field and combo box have a text field's corners outside a toolbar.
**Lists:** the selection of a table is the accent at 82 % (dark), 88 % (light), gray 70 without the focus. In a source list it is the plain accent, or gray without the focus, and the title is bold
either way. A menu's selected item is the plain accent (it was darker in 26). The list of a combo box is not photographed yet.
