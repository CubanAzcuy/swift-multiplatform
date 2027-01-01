# How the Linux desktops look

What GNOME, KDE Plasma, COSMIC and Cinnamon do for the common controls, read from their
sources and guidelines on 2026-12-23. It feeds the optional looks in
`SwiftMultiplatformLinuxStyles`.

Sizes are logical pixels as written in the source. Nothing here was measured on screen.
"Not read" means nobody looked, not that the desktop has nothing.

## The module: SwiftMultiplatformLinuxStyles

Linux only, a product of its own. Material stays as it is; an app takes this instead or beside it.

```swift
// The running desktop's look.
// LinuxTheme(style: .breeze, dark: true) fixes one.
LinuxTheme {
    LinuxGroup("Sound") {
        LinuxRow("Mute", first: true) {
            LinuxSwitch(muted.value) { muted.value = $0 }
        }
    }
}
```

The look comes from `XDG_CURRENT_DESKTOP`: GNOME `adwaita`, KDE `breeze`, COSMIC `cosmic`,
X-Cinnamon `mintY`. **Any other desktop gets Adwaita**: it is GTK's own default shape, the toolkit
most programs on other desktops use, and it takes the portal's dark mode and accent.

| Followed while the app runs | From |
| --- | --- |
| Dark or light, accent, high contrast, text size | Settings portal |
| Colour scheme and accent on KDE | `kdeglobals` |
| Mode, colours, accent, corners, spacing, glass on COSMIC | `~/.config/cosmic`, the built theme |

It looks once a second at those files and at a `dbus-monitor` on the portal's change signal. A system without the dbus tools
(Fedora's GNOME) is asked with `gdbus` instead.

Controls: `LinuxButton` (normal, suggested, destructive, flat), `LinuxSwitch`, `LinuxCheckbox`,
`LinuxRadio`, `LinuxSlider`, `LinuxTextField`, `LinuxSearchField`, `LinuxNumberField`,
`LinuxDropDown`, `LinuxMenu`, `LinuxTabs`, `LinuxGroup`, `LinuxRow`, `LinuxSideRow`,
`LinuxHeaderBar`, `LinuxScrollbar`, `LinuxDialog`, `LinuxTooltip`, `LinuxProgressBar`,
`LinuxDateField`, `LinuxCalendar`, `LinuxTimeField`. What they do (press, toggle, choose, focus,
screen reader) is the foundation's, the same in every look. The test app's page "Linux styles"
shows all of them and switches between the four looks.

Date and time behave alike everywhere: a field to type in (`2026-12-23`, `14:30`) with a popover
under it. In the calendar the arrows move between days, Page Up and Page Down change the month,
Enter chooses, Escape closes. Breeze and Mint-Y keep the choice until Select or OK; Adwaita and
COSMIC take it at once. No clock dial.

Also followed: each desktop's own font and size, when installed (`fc-list`); none is shipped. Cinnamon's
accent comes from the theme name (`Mint-Y-Aqua`), green without one.

More pieces: `LinuxExpanderRow`, `LinuxSideHeading`, `LinuxFooter`, `LinuxToolbar`, `LinuxTable` and a small
set of our own one colour drawings (`LinuxSign`). The wheel steps number fields, time columns and the calendar.

Pictures are in `looks/` (2x2: top KDE, GNOME; bottom COSMIC, Cinnamon; `narrow-*` is 400 wide;
`kde-live-date.png` is a live window driven by X input inside weston).

Not done:

- The blur of the desktop behind the window (COSMIC, KWin); it needs `window.cpp`. The theme has the
  see through colours ready.
- Month and day names and the controls' own words are in English, German, Spanish, French, Italian and
  Portuguese; English in every other language. Weeks start on the system's day (`LinuxDate.firstWeekday`).

Tried on the real desktops on 2026-12-30 (Fedora 45, virtual machines; the test app built on Ubuntu 26.04):
the right look came up by itself on GNOME, COSMIC and Cinnamon, the calendar opened, the window closed and
opened again. COSMIC and Cinnamon followed dark, light and the accent while the app ran. GNOME did not
follow dark, because it has no `dbus-send`; with `gdbus` it does, tried again on 2026-12-31.
- Run live only on the KDE look, in weston; not tried on a real GNOME, COSMIC or Cinnamon session.

## What every Linux app gets from the desktop

This is in `SwiftMultiplatform` itself, with or without the looks.

| What | How |
| --- | --- |
| Dark or light | SDL, followed while the app runs |
| Text size | Portal `text-scaling-factor`; on Cinnamon its own setting; on KDE the interface font's size against 10 points |
| Font of text with no family of its own | The desktop's interface font: portal `font-name`, `kdeglobals`, or Cinnamon's setting |
| Accent | `dynamicLightColorScheme()` and `dynamicDarkColorScheme()`; also `LinuxDesktop.shared.accentColor` |
| File dialogs | `LinuxDesktop.shared.openFiles`, `saveFile`, `chooseFolder`: the file chooser portal, else zenity |
| Notifications | `LinuxDesktop.shared.notify(id:title:body:)`: the notification portal, else `notify-send` |
| Window frame | The desktop's on KDE and COSMIC; on GNOME libdecor draws it, when SDL was built with it |

Text size, font, accent and contrast are read again when the window gets the focus.

## Date and time: who has a native picker

| Desktop | Toolkit date picker | Toolkit time picker | What its own apps do |
| --- | --- | --- | --- |
| GNOME | **No picker.** A month grid only, [GtkCalendar][gtkcal] | **None** | [Calendar][gcal-date] puts the grid in a popover under a row. The time is [typed, or set with two spin buttons][gcal-time] |
| KDE Plasma | **Yes**, [Kirigami Addons][ka-date] (a dialog). Widgets apps have [KDateComboBox][kdate] | **Yes**, [TimePicker][ka-time] (three tumblers). Widgets apps have [KTimeComboBox][ktime] | [Form rows][ka-form] show the value and open the dialog |
| COSMIC | **No picker.** A month grid widget only, [calendar][cos-cal] | **None** found in the [widget folder][cos-widgets] | Settings has [no date or time editor in its date page source][cos-date]: clock format and time zone |
| Cinnamon | **No picker.** GTK 3 `Gtk.Calendar` | **None** | Settings writes [its own two dialogs][cin-chooser] |

Cinnamon, COSMIC and GNOME therefore have no "native" picker to copy. A look for them is a
drawing built from their calendar grid, popover, entry and spin button.

## Choosing a date

| Desktop | Opens as | Inside | Sizes | Keyboard and mouse |
| --- | --- | --- | --- | --- |
| GNOME | Popover from a row or entry ([row][gcal-date], [entry][gcal-entry]) | Month grid with week numbers, margins 12 | Entry 11 characters wide. Day numbers padding 3, radius 9, tabular figures ([calendar style][adw-cal]) | Arrows move by day. Ctrl+Left/Right change month. Scroll wheel changes month ([source][gtkcal]) |
| KDE | Modal dialog, centred. Width at most 20 grid units = 360 ([form row][ka-form], [popup][ka-popup]) | Buttons day / month / year, previous, next, today. Month, year and decade views. Cancel and Select, or accept on click (`autoAccept`) | Padding 8. Dim behind 30% black | `KDateComboBox`: Up/Down one day, PageUp/PageDown one month, wheel one day ([source][kdate-cpp]) |
| COSMIC | The app chooses. The widget is only the grid | Heading with the date and weekday, previous and next, 6 weeks | 360 wide. Day cells 44 x 44. Selected day is the accent button, today the grey button ([source][cos-cal]) | No key handling in the widget file |
| Cinnamon | Modal dialog "Select a date" from a button that shows the long date | "Today" button, GTK calendar, Cancel and OK ([source][cin-chooser]) | Margins 20, spacing 15 | GTK 3 calendar's own. Not read |

## Choosing a time

| Desktop | Opens as | Inside | Sizes | Keyboard and mouse |
| --- | --- | --- | --- | --- |
| GNOME | An entry row the user types into, plus a clock button with a popover below ([source][gcal-time]) | Two vertical spin buttons, hour and minute, with ":". AM/PM toggle group only on a 12 hour clock. A time zone button | Not set in the file | Spin buttons wrap. Page step 5 hours, 10 minutes. The entry rewrites itself as `%R` or `%I:%M %p` |
| KDE | Modal dialog ([popup][ka-timepopup]) | Three tumblers: hour, minute, AM/PM ([source][ka-time]) | Height 10 grid units = 180 | Left/Right move between tumblers. `KTimeComboBox`: Up/Down one minute, PageUp/PageDown one hour, typed with an input mask ([source][ktime-cpp]) |
| COSMIC | None | [Spin button][cos-spin] is what exists | Spin button value box 48 wide | Not read |
| Cinnamon | Modal dialog "Select a time" from a button that shows the time | Hour and minute in extra large bold, an up and a down arrow for each, seconds optional. No typing ([source][cin-chooser]) | Not set in the file | Click the arrows |

## Buttons

| Desktop | Shape | Size | Motion | Source |
| --- | --- | --- | --- | --- |
| GNOME | Radius 9, bold text, fill is the text colour at 10%, 15% hover, 30% pressed | At least 24 high, padding 5 x 10 | 200 ms, ease-out-quad | [style][adw-buttons], [common][adw-common] |
| KDE | Radius 5, 1 px border, border takes the accent on hover, press and focus | Font height + 12. Widgets style: at least 80 wide | 100 ms | [QML][br-qml] (installed `ButtonBackground.qml`), [metrics][br-metrics] |
| COSMIC | Pill (radius 160). Focus draws a 2 px border | 32 high in the sidebar ([nav bar][cos-nav]) | Not read | [style][cos-button], [corners][cos-corner] |
| Cinnamon (Mint-Y) | Radius 3 | At least 22 x 20, padding 5 x 8 | 200 ms, ease-out-quad | [style][mint] |

Guidance: GNOME labels dialog buttons with a verb, not OK ([HIG][hig-dialogs]).

## Switches

| Desktop | Size and shape | Motion | When to use it | Source |
| --- | --- | --- | --- | --- |
| GNOME | Radius 14, padding 3, round 20 knob | GTK: 100 ms | Preferred over check boxes for on/off settings | [style][adw-switch], [GtkSwitch][gtkswitch], [HIG][hig-switch] |
| KDE | Height = font height, width twice that, pill | 100 ms | Only for changes that apply at once | [QML][br-qml] (`SwitchIndicator.qml`), [HIG][khig-input] |
| COSMIC | 24 high, pill, knob margin 2 | 200 ms | Not read | [widget][cos-toggler], [style][cos-style] |
| Cinnamon | 52 x 24, drawn from images | Not read | Not read | [style][mint] |

## Check boxes and radio buttons

| Desktop | Shape and size | Notes | Source |
| --- | --- | --- | --- |
| GNOME | Check radius 6, 14 plus padding 3. Radio round | | [style][adw-checks] |
| KDE | Side = font height, radius 5. Widgets style: 20, radius 4 | For everything that waits for OK or Apply | [QML][br-qml], [metrics][br-metrics], [HIG][khig-input] |
| COSMIC | Radius 4, 1 px border when off, accent fill when on | | [style][cos-style] |
| Cinnamon | 16 x 16 | | [style][mint] |

## Sliders

| Desktop | Track | Knob | Source |
| --- | --- | --- | --- |
| GNOME | Rounded track 6 high, 200 ms changes | A 24 x 18 pill | [style][adw-scale] |
| KDE | A third of the font height, made even. Fill moves in 200 ms | Round, side = font height. Widgets style: 20, track 6 | [QML][br-qml] (`Units.qml`, `SliderGroove.qml`), [metrics][br-metrics] |
| COSMIC | 4 high, accent then grey | 26 round, accent. A ring appears on hover and drag | [style][cos-style] |
| Cinnamon | Trough padding 4, radius 5 | 15 x 15 | [style][mint] |

KDE pairs a slider with a spin box when the exact value matters ([HIG][khig-input]).

## Text fields

| Desktop | Shape and size | Notes | Source |
| --- | --- | --- | --- |
| GNOME | Radius 9, at least 34 high, padding 0 x 9. In settings, the label sits inside an entry row at least 50 high | | [entries][adw-entries], [lists][adw-lists] |
| KDE | Radius 5. Widgets style frame 6 | Prefer a control that cannot hold a wrong value. Show errors in an inline message | [metrics][br-metrics], [HIG][khig-input] |
| COSMIC | Radius 8, 1 px divider border | | [style][cos-style] |
| Cinnamon | Radius 3, padding 5 x 8 | 200 ms | [style][mint] |

## Drop-downs

| Desktop | Behaviour and shape | Source |
| --- | --- | --- |
| GNOME | A button that opens a popover list. Popover radius 15, padding 8 | [HIG][hig-dropdown], [popovers][adw-popovers] |
| KDE | Combo box for up to about 10 items. Frame 6 | [HIG][khig-input], [metrics][br-metrics] |
| COSMIC | Button with a menu, radius 16 | [widget][cos-dropdown], [style][cos-style] |
| Cinnamon | Combo button, padding 3 top and bottom, 16 arrow | [style][mint] |

## Menus

| Desktop | Row and shape | Source |
| --- | --- | --- |
| GNOME | Rows at least 32 high, padding 0 x 12, radius 9. Menu at least 120 wide. Separator margin 6 | [style][adw-menus] |
| KDE | Item margin 4, frame radius 5 | [metrics][br-metrics] |
| COSMIC | Radius and row size not read | [menu source][cos-menu] |
| Cinnamon | Rows radius 2, padding 8 left and right, the accent fills the hovered row | [style][mint] |

## Dialogs

| Desktop | Shape and layout | Motion | Source |
| --- | --- | --- | --- |
| GNOME | Radius 15. A header bar, a heading, Cancel and a verb. A floating sheet inside the window | Spring, damping 0.62, stiffness 500 | [style][adw-dialogs], [sheet][adw-sheet], [HIG][hig-dialogs] |
| KDE | Footer with Cancel and accept. Dim 30% black | 200 ms fade, InOutQuad | [popup][ka-popup], [units][k-units] |
| COSMIC | Radius and width not read | Not read | [widget][cos-dialog] |
| Cinnamon | A separate window from GTK, Cancel then OK | Window manager's | [example][cin-chooser] |

KDE asks for as few dialogs as possible and never one from another ([HIG][khig-input]).

## Tabs

| Desktop | Shape and size | Source |
| --- | --- | --- |
| GNOME | Tab bar at least 34 high, radius 9, 150 ms. View switcher at least 34 | [tabs][adw-tabs], [switcher][adw-switcher], [HIG][hig-tabs] |
| KDE | Widgets style: at least 80 x 30 | [metrics][br-metrics] |
| COSMIC | Segmented button and tab bar widgets. Sizes not read | [tab bar][cos-tabbar] |
| Cinnamon | Radius 3, padding 2 x 10 | [style][mint] |

## Lists with settings

| Desktop | Look | Source |
| --- | --- | --- |
| GNOME | Boxed list: a card, radius 12, rows at least 50 high, header padding 8 x 12, spacing 12 | [lists][adw-lists], [HIG][hig-lists] |
| KDE | Form cards with full width rows and separators (Kirigami Addons) | [form row][ka-form] |
| COSMIC | Settings sections and items. Items wrap under 200 width | [section][cos-section], [item][cos-item] |
| Cinnamon | A label at the left, the control at the right | [settings widgets][cin-settings] |

## Sidebars

| Desktop | Look | Source |
| --- | --- | --- |
| GNOME | Rows at least 36 high, padding 0 x 8, radius 9, margin 6 | [style][adw-sidebars], [HIG][hig-sidebars] |
| KDE | Kirigami drawers and page rows. Sizes not read | [Kirigami][kirigami] |
| COSMIC | Nav bar: buttons 32 high, padding 16 x 8, padding 8 around | [source][cos-nav] |
| Cinnamon | 1 px border at the side, label padding 6 x 12 | [style][mint] |

## Title bars

| Desktop | Who draws it | Size | Source |
| --- | --- | --- | --- |
| GNOME | The app: a header bar with its buttons | 47 high, padding 6 7 7 7 | [style][adw-header], [HIG][hig-headers] |
| KDE | Usually the window manager, with the app's toolbar under it | Margin 4 in the decoration metrics | [metrics][br-metrics] |
| COSMIC | The app: a header bar | Content 32 high plus padding. Density changes it | [source][cos-header] |
| Cinnamon | GTK header bar or the window manager | At least 46 | [style][mint] |

## Scroll bars

| Desktop | Look | Motion | Source |
| --- | --- | --- | --- |
| GNOME | Overlay: a 3 px line that grows to 8 wide, at least 40 long | 200 ms | [style][adw-scroll] |
| KDE | Widgets style: 21 reserved, slider 8 wide, at least 20 long | Not read | [metrics][br-metrics] |
| COSMIC | Radius 8 | Not read | [style][cos-style] |
| Cinnamon | 6 wide, radius 8 | 300 ms, ease-out-quad | [style][mint] |

## Focus rings

| Desktop | Ring | Source |
| --- | --- | --- |
| GNOME | 2 px, inside the control, or outside for switches | [mixin][adw-drawing] |
| KDE | The control's border and a ring take the focus colour | [QML][br-qml] (`ButtonBackground.qml`) |
| COSMIC | 1 px accent outline and a 2 px border | [button style][cos-button] |
| Cinnamon | 1 px dashed, text colour at 30%, 3 px inside | [drawing][mint-drawing] |

## Spacing, corners, fonts, motion

| Desktop | Spacing | Corners | Font | Times |
| --- | --- | --- | --- | --- |
| GNOME | 6 and 12 | Button, menu, row 9. Card 12. Popover, dialog 15 | [Adwaita Sans][hig-type], from Inter | Controls 200 ms, ease-out-quad (0.25, 0.46, 0.45, 0.94). [Common][adw-common] |
| KDE | 4, 6, 8. Grid unit 18 | 5 | The user's system font. Not read from a machine | Long 200, short 100, very short 50, very long 400. 0 with reduced motion ([units][k-units]) |
| COSMIC | 4 8 12 16 24 32 48 64. Compact and spacious sets ([spacing][cos-spacing]) | 4, 8, 16, 32, 160. Round, slightly round or square ([corners][cos-corner]) | Open Sans ([font][cos-font]) | Switch 200 ms |
| Cinnamon | 5 and 8 | 2 to 3 | Not read | 200 ms ([style][mint]) |

Dark mode, accent and contrast come from the desktop for all four, through the settings
portal.

## COSMIC: what a user can change, and frosted glass

Read from the default branches of [libcosmic][cos-license], [cosmic-settings][cs-frosted],
[cosmic-comp][cc-effect] and [cosmic-settings-daemon][csd-main] on 2026-12-23. Frosted glass
shipped with [COSMIC Epoch 1.3][epoch13] (2026-07-14). The newest release listed was
[Epoch 1.12.0][epoch112] (2026-12-01). The version on the author's COSMIC machine is not known.
System76's [theming page][s76-theming] shows themes, panel, fonts and icons; it says nothing
about frosted glass or versions.

### Where the settings are

One file per key, written as RON, under `~/.config/cosmic/<name>/v<version>/<key>`. A key the
user never set comes from the system's `cosmic` data folders ([cosmic-config][cos-config]).

| Name | Version | Holds |
| --- | --- | --- |
| `com.system76.CosmicTheme.Mode` | 1 | `is_dark` (bool, true), `auto_switch` (bool, false) ([mode][cos-mode]) |
| `com.system76.CosmicTheme.Dark.Builder`, `.Light.Builder` | 2 | What the user chose ([theme][cos-theme]) |
| `com.system76.CosmicTheme.Dark`, `.Light` | 2 | The theme built from the builder: colours, sizes, glass. **An app reads this** |
| `com.system76.CosmicTk` | 1 | Toolkit settings ([config][cos-tk]) |

An app reads `Mode.is_dark`, then the Dark or the Light theme.

### Settings and defaults

| Setting (key) | Type | Default | In Settings |
| --- | --- | --- | --- |
| `palette` | named colours; dark, light and high contrast palettes | dark | Mode, colour scheme |
| `accent` | optional colour | palette's blue | Accent colour |
| `success`, `warning`, `destructive` | optional colour | palette's | |
| `bg_color`, `primary_container_bg`, `secondary_container_bg` | optional colour | palette's | Background and container colours |
| `neutral_tint` (built as `control_tint`) | optional colour | none | Control component tint |
| `text_tint` | optional colour | none | Text tint |
| `corner_radii` | five radii | 4, 8, 16, 32, 160 | Style: round, slightly round, square |
| `spacing` | nine steps | standard | Interface density |
| `gaps` | two numbers, outer and inner | 0, 8 | Gaps around tiled windows |
| `active_hint` | number | 3 | Active window hint size |
| `window_hint` | optional colour | none | Accent as the active window hint |
| `frosted` | 14 steps, `ExtremelyLow` to `ExtremelyHigh2` | `Medium` | Frost thickness (slider 0 to 13) |
| `alpha_map` | one alpha for each step | 0.90 down to 0.60 | Glass opacity (slider 0 to 1) |
| `frosted_windows`, `frosted_system_interface`, `frosted_panel`, `frosted_applets` | bool | false | The four switches |
| `frosted_maximized_apps` | bool | false | Not seen in the screenshots |
| `icon_theme`, `cursor_theme` | name | `Cosmic`, the session's | Icons, cursor |
| `font`, `mono_font` | family, weight, width, style | Open Sans, Noto Sans Mono ([font][cos-font]) | Fonts |
| CosmicTk `interface_density`, `header_size` | compact, standard, spacious | standard | Interface density ("Comfortable" is standard) |
| CosmicTk `show_minimize`, `show_maximize` | bool | true | Window buttons |
| CosmicTk `apply_theme_global` | bool | false | Apply the theme to GNOME apps |

These are the defaults in the code. A distribution can ship others. High contrast is read from
the palette. A reduced motion setting was not looked for.

How glass works out ([build][cos-theme], [settings page][cs-frosted]):

- The alpha of containers is `alpha_map[frosted]` when any of the four switches is on, else 1.
  Glass opacity moves the whole `alpha_map` up or down.
- The theme also carries `transparent_background`, `transparent_primary` and
  `transparent_secondary` container colours.
- Settings offers three styles: Frosted (step 6, opacity 0.5), Glassy (step 5, opacity 3/14) and
  Custom.
- The compositor takes the blur strength from the same `frosted` step ([compositor][cc-render]).
  Its blur is not set by the app.
- A maximised window is drawn solid unless `frosted_maximized_apps` is on ([app][cos-app]).

### How a running app hears of a change

Either watch the folder for file changes ([cosmic-config][cos-config]), or ask the settings
daemon over D-Bus: `com.system76.CosmicSettingsDaemon`, `WatchConfig`, then the signal
`changed(id, key)` of `com.system76.CosmicSettingsDaemon.Config` ([daemon][csd-main],
[client][cos-dbus]). The accent and dark mode also come through the settings portal. The glass
settings are only in COSMIC's own config.

## The blurred desktop behind a window

An app cannot see what is behind its window. Only the compositor can blur it. The app makes its
window transparent, paints a translucent fill, and tells the compositor which region to blur.

| Compositor | Protocol | Since |
| --- | --- | --- |
| COSMIC (cosmic-comp) | [`ext_background_effect_manager_v1`][ext-bg], the shared Wayland protocol ([handler][cc-effect]). libcosmic asks for the whole window ([window][iced-blur]). Corners come from its own [`cosmic-corner-radius`][cos-radius] | Epoch 1.3 |
| KDE (KWin) | [`org_kde_kwin_blur`][kwin-blur], KDE's own, and `ext_background_effect` from [KWin 6.7][kwin-ext] | 6.7 for the shared one |
| GNOME (Mutter) | `ext_background_effect` ([source][mutter-effect]) | [51][mutter-news] |
| Cinnamon (Muffin) | **None found** in its [build file][muffin-meson] | |

On the KDE test machine (KWin 6.6.6, a virtual machine) the compositor advertised neither
protocol on 2026-12-23. So an app must look at what is offered every time: the global may be
missing, and the shared protocol sends a `capabilities` event that says whether blur works
([protocol][ext-bg]). With no blur, the fill must be solid.

What SDL3 needs:

1. The window made with `SDL_WINDOW_TRANSPARENT` ([SDL_video.h][sdl-video]) and drawn with an
   alpha channel. The window on the `linux-window` branch asks for `SDL_GL_ALPHA_SIZE` 0 today,
   which is an opaque one.
2. The `wl_display` and `wl_surface` from the window properties
   `SDL.window.wayland.display` and `SDL.window.wayland.surface` ([SDL on Wayland][sdl-wayland]).
3. Our own small Wayland client code for the two blur protocols, on that display. SDL has no
   call for blur that was found. Blur on X11 was not looked into: leave those windows solid.

### This is not Haze

| | Compositor blur | Haze (ours) |
| --- | --- | --- |
| Blurs | the desktop and other windows | our own content under a panel, bar or sheet |
| Done by | the compositor | our renderer |

The author's three pictures: the terminal, the pale Settings window and the dark Settings window
all need **compositor blur**. The sidebar is a translucent fill over that blur. The side drawer
is nearly opaque and shows nothing of the page, so **none of the three needs Haze**. Haze is for
a glass surface over our own scrolling content.

## GNOME: the measure for our look

From the author's pictures: app windows are opaque. The see-through panel menus, quick settings
and dock belong to GNOME Shell and its extensions, which an app does not draw. So the GNOME look
has **no window glass by default**.

Blur behind a window: Mutter offers it to apps through `ext_background_effect_manager_v1`
since [Mutter 51][mutter-news] ([source][mutter-effect]; it announces the blur capability to
whoever binds it). GNOME 49 and 50 do not have it. libadwaita paints its windows with a solid
[colour][adw-vars].

### Parts seen in the pictures

| Part | Rule | Source |
| --- | --- | --- |
| Header bar | 47 high, padding 6 7 7 7. A view switcher (icon and label) in the middle, round window buttons at the end | [header][adw-header], [switcher][adw-switcher] |
| Centred column | At most 600 wide, starts to narrow from 400 (`AdwClamp`, which the preferences page uses) | [clamp][adw-clamp], [page][adw-prefs] |
| Boxed list | Card radius 12, thin separators in the card shade colour, title with a dim subtitle, controls at the row's end | [lists][adw-lists] |
| Left pane | Permanent. A quarter of the width, at least 180 and at most 280. Its own header | [split view][adw-split] |
| Pane row | At least 36 high, padding 0 8, radius 9. The selected row has a grey fill | [sidebars][adw-sidebars] |
| Switch | Radius 14, padding 3, knob 20: accent when on, white knob | [switch][adw-switch] |
| Focus ring | 2 wide, accent, around the whole row | [mixin][adw-drawing] |
| Dialog | Inside the window, dims it, radius 15, own header bar with a round close button | [dialogs][adw-dialogs], [HIG][hig-dialogs] |

### Colours ([CSS variables][adw-vars])

| Name | Light | Dark |
| --- | --- | --- |
| Window background | #fafafb | #222226 |
| Window text | rgb(0 0 6 / 80%) | #ffffff |
| View | #ffffff | #1d1d20 |
| Header bar | #ffffff | #2e2e32 |
| Sidebar | #ebebed | #2e2e32 |
| Card | #ffffff | rgb(255 255 255 / 8%) |
| Dialog | #fafafb | #36363a |
| Popover | #ffffff | #36363a |
| Card shade (separators) | rgb(0 0 6 / 7%) | rgb(0 0 6 / 36%) |

Accent colours the user can pick: blue #3584e4 (default), teal #2190a4, green #3a944a, yellow
#c88800, orange #ed5b00, red #e62d42, pink #d56199, purple #9141ac, slate #6f8396. An app reads
the accent and dark mode from the [settings portal][portal-settings].

## KDE Plasma: the measure for our look

From the author's pictures: app windows (Discover, System Settings) are opaque. The launcher, the
panel calendar and the panel are slightly see-through with blur: that is Plasma's shell. KWin
offers blur to apps too (table above), but it is **not the default** for our KDE look.

| Part seen in the pictures | What we take |
| --- | --- |
| Title bar | Title in the middle, window buttons at the end (drawn by the window manager) |
| Toolbar row | Search field over the left pane, page title to its right |
| Left pane | Permanent. Icon and label rows, the selected one filled with a light tint of the accent, small corners, group headings with a line, a chevron on rows with more, the scroll bar in its own strip |
| Content | White cards with a thin border in two columns, buttons with a thin border, a footer with Reset and Apply |
| Controls | Radio buttons with a line that explains, a slider with tick marks, a small switch |

Colours from [BreezeLight][br-light] and [BreezeDark][br-dark] (r, g, b):

| Name | Light | Dark |
| --- | --- | --- |
| Window | 239 240 241 | 32 35 38 |
| View | 255 255 255 | 20 22 24 |
| Button | 252 252 252 | 41 44 48 |
| Text | 35 38 41 | 252 252 252 |
| Dim text | 112 125 138 | 161 169 177 |
| Accent (default) | 61 174 233 | 61 174 233 |

The pictures show a green accent in one and blue in the other: the user's accent and colour scheme
(`kdeglobals`, or the settings portal) decide.

### Two KDE calendars

| | The panel's calendar ([header][pw-header], [days][pw-days], GPL 2 or later) | Kirigami Addons [date dialog][ka-popup] (LGPL) |
| --- | --- | --- |
| Where | Under the clock | A modal dialog for forms |
| Head | Month name; tabs Days, Months, Years with an accent line | Segmented button day, month, year |
| Move | Previous, Today, next | Previous, next, today |
| Days | Neighbouring months dimmed, the selected day a filled square with a border | Month grid |
| End | None: clicking is enough | Cancel and Select |

Our KDE picker takes the **grid, head and tabs from the panel's calendar**, and **Cancel and Select
and the typed field from Kirigami Addons**. Hanging under the field instead of standing in the
middle is ours (see the proposal).

## Cinnamon: the measure for our look

From the author's pictures: opaque windows, the title in the middle, small window buttons with the
close button a filled accent circle.

| Part seen in the pictures | What we take |
| --- | --- |
| Settings window | Joined tab buttons in the middle, the active one filled with the accent. A bold group heading over a bordered white box, thin separators |
| Controls | Switch with a check mark when on and a cross when off, drop-down with a filled triangle, number field with joined minus and plus, a full width button in the box |
| Update Manager | Menu bar, toolbar with an icon over its label, table with column headings and check boxes, tabs below, a status line |
| Panel calendar | Weekday and full date on top, month and year each with arrows, neighbouring months dimmed, the chosen day a filled circle, "Date and Time Settings" below ([applet][cin-applet], [grid][cin-grid]) |

Our Cinnamon date picker takes the **head and grid from the panel's calendar** and **Today,
Cancel, OK and the modal behaviour from the Settings app's dialog** ([source][cin-chooser]).
Hanging under the field is ours. The fourth of the author's pictures (quick settings, orange) is
Ubuntu's GNOME with the Yaru theme, not Cinnamon: the GNOME look has to take Ubuntu's accent and
look right with it.

### Themes the user can exchange

Window borders, icons, controls, pointer and desktop are chosen separately. An app can read:

| What | Where | Source |
| --- | --- | --- |
| Controls theme name | `org.cinnamon.desktop.interface gtk-theme` (also `icon-theme`, `cursor-theme`, `font-name`) | [schema][cin-schema] |
| Dark or light | Portal `org.freedesktop.appearance color-scheme` | [xapp portal][xapp-portal] |
| Accent | Portal `accent-color`: the theme's own `accent_color`, else the `accent-rgb` setting, else "no preference" | [xapp portal][xapp-portal] |
| High contrast | Portal `contrast` | [xapp portal][xapp-portal] |

The xapp portal serves Cinnamon, MATE and XFCE. We cannot draw a theme we do not know. Proposal:
whatever the theme's name, use the Mint-Y shape with the portal's dark or light and accent, and
Mint-Y's green (#35a854) when there is no accent.

Colours of Mint-Y ([colours][mint-colors], [accents][mint-accents]): base #FFFFFF light and
#333339 dark, header #EBEBED light and #222226 dark, window 5% lighter than the header, text 87%
black or white, accent #35a854 with named variants (Aqua #1f9ede and others).

## Licences

We write our own drawing code and copy no stylesheet, icon or code. Numbers and behaviour
are what we take.

| Source | Licence | Checked in |
| --- | --- | --- |
| GTK (`gtkcalendar.c`, `gtkswitch.c`) | LGPL 2.1 or later | File header |
| libadwaita | LGPL 2.1 or later | [meson.build][adw-meson] |
| GNOME Calendar | GPL 3 or later: read only | Source headers |
| GNOME HIG | Not checked | |
| Kirigami Addons pickers | LGPL 2.1 or later | SPDX lines of the installed files |
| KDE Breeze QML | LGPL 2.1, 3 or KDE accepted | SPDX lines of the installed files |
| Breeze widgets style metrics | GPL 2.0 or later: read only | File header |
| KWidgetsAddons combo boxes | LGPL 2.0 or later | SPDX lines |
| KDE HIG | CC BY-SA 4.0 | Page footer |
| libcosmic | MPL 2.0 | [LICENSE][cos-license], SPDX lines |
| mint-themes | GPL 3 or later: read only | [debian/copyright][mint-licence] |
| Cinnamon settings | GPL 2.0: read only | [COPYING][cin-licence] |
| python3-xapp | [COPYING][xapp-licence] not identified | |
| cosmic-settings, cosmic-comp, cosmic-settings-daemon | GPL 3: read only | LICENSE files |
| Wayland `ext-background-effect` XML | MIT style | The file's notice |
| KDE `blur.xml`, KWin and Mutter sources | LGPL or GPL: read, and check the XML's SPDX line before generating code from it | File headers |

## What the four share

- A month grid with previous and next is the date picker everywhere. It hangs under the
  field (GNOME) or sits in a small dialog (KDE, Cinnamon).
- Nobody draws a clock dial. Time is typed, spun, or rolled.
- The desktop apps let the keyboard do the work: typing in GNOME, arrows and page keys in
  KDE.

[gtkcal]: https://gitlab.gnome.org/GNOME/gtk/-/raw/main/gtk/gtkcalendar.c
[gtkswitch]: https://gitlab.gnome.org/GNOME/gtk/-/raw/main/gtk/gtkswitch.c
[gcal-date]: https://gitlab.gnome.org/GNOME/gnome-calendar/-/raw/main/src/gui/event-editor/gcal-date-chooser-row.blp
[gcal-entry]: https://gitlab.gnome.org/GNOME/gnome-calendar/-/raw/main/src/gui/event-editor/gcal-date-selector.blp
[gcal-time]: https://gitlab.gnome.org/GNOME/gnome-calendar/-/raw/main/src/gui/event-editor/gcal-date-time-chooser.blp
[adw-cal]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/src/stylesheet/widgets/_calendar.scss
[adw-buttons]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/src/stylesheet/widgets/_buttons.scss
[adw-common]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/src/stylesheet/_common.scss
[adw-drawing]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/src/stylesheet/_drawing.scss
[adw-switch]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/src/stylesheet/widgets/_switch.scss
[adw-checks]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/src/stylesheet/widgets/_checks.scss
[adw-scale]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/src/stylesheet/widgets/_scale.scss
[adw-entries]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/src/stylesheet/widgets/_entries.scss
[adw-lists]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/src/stylesheet/widgets/_lists.scss
[adw-popovers]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/src/stylesheet/widgets/_popovers.scss
[adw-menus]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/src/stylesheet/widgets/_menus.scss
[adw-dialogs]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/src/stylesheet/widgets/_dialogs.scss
[adw-sheet]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/src/adw-floating-sheet.c
[adw-tabs]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/src/stylesheet/widgets/_tab-view.scss
[adw-switcher]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/src/stylesheet/widgets/_view-switcher.scss
[adw-sidebars]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/src/stylesheet/widgets/_sidebars.scss
[adw-header]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/src/stylesheet/widgets/_header-bar.scss
[adw-scroll]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/src/stylesheet/widgets/_scrolling.scss
[adw-meson]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/meson.build
[hig-dialogs]: https://developer.gnome.org/hig/patterns/feedback/dialogs.html
[hig-switch]: https://developer.gnome.org/hig/patterns/controls/switches.html
[hig-dropdown]: https://developer.gnome.org/hig/patterns/controls/drop-downs.html
[hig-tabs]: https://developer.gnome.org/hig/patterns/nav/tabs.html
[hig-lists]: https://developer.gnome.org/hig/patterns/containers/boxed-lists.html
[hig-sidebars]: https://developer.gnome.org/hig/patterns/nav/sidebars.html
[hig-headers]: https://developer.gnome.org/hig/patterns/containers/header-bars.html
[hig-type]: https://developer.gnome.org/hig/guidelines/typography.html
[ka-date]: https://invent.kde.org/libraries/kirigami-addons/-/blob/master/src/dateandtime/DatePopup.qml
[ka-popup]: https://invent.kde.org/libraries/kirigami-addons/-/blob/master/src/dateandtime/DatePopup.qml
[ka-time]: https://invent.kde.org/libraries/kirigami-addons/-/blob/master/src/dateandtime/TimePicker.qml
[ka-timepopup]: https://invent.kde.org/libraries/kirigami-addons/-/blob/master/src/dateandtime/TimePopup.qml
[ka-form]: https://invent.kde.org/libraries/kirigami-addons/-/blob/master/src/formcard/FormDateTimeDelegate.qml
[kdate]: https://invent.kde.org/frameworks/kwidgetsaddons/-/blob/master/src/kdatecombobox.h
[ktime]: https://invent.kde.org/frameworks/kwidgetsaddons/-/blob/master/src/ktimecombobox.h
[kdate-cpp]: https://invent.kde.org/frameworks/kwidgetsaddons/-/blob/master/src/kdatecombobox.cpp
[ktime-cpp]: https://invent.kde.org/frameworks/kwidgetsaddons/-/blob/master/src/ktimecombobox.cpp
[kirigami]: https://invent.kde.org/frameworks/kirigami
[k-units]: https://invent.kde.org/frameworks/kirigami/-/blob/master/src/platform/units.cpp
[br-qml]: https://invent.kde.org/plasma/qqc2-breeze-style
[br-metrics]: https://invent.kde.org/plasma/breeze/-/blob/master/kstyle/breezemetrics.h
[khig-input]: https://develop.kde.org/hig/getting_input/
[cos-widgets]: https://github.com/pop-os/libcosmic/tree/master/src/widget
[cos-cal]: https://github.com/pop-os/libcosmic/blob/master/src/widget/calendar.rs
[cos-date]: https://github.com/pop-os/cosmic-settings/blob/master/cosmic-settings/src/pages/time/date.rs
[cos-spin]: https://github.com/pop-os/libcosmic/blob/master/src/widget/spin_button.rs
[cos-button]: https://github.com/pop-os/libcosmic/blob/master/src/theme/style/button.rs
[cos-style]: https://github.com/pop-os/libcosmic/blob/master/src/theme/style/iced.rs
[cos-corner]: https://github.com/pop-os/libcosmic/blob/master/cosmic-theme/src/model/corner.rs
[cos-spacing]: https://github.com/pop-os/libcosmic/blob/master/cosmic-theme/src/model/spacing.rs
[cos-nav]: https://github.com/pop-os/libcosmic/blob/master/src/widget/nav_bar.rs
[cos-toggler]: https://github.com/pop-os/libcosmic/blob/master/src/widget/toggler.rs
[cos-dropdown]: https://github.com/pop-os/libcosmic/blob/master/src/widget/dropdown/mod.rs
[cos-menu]: https://github.com/pop-os/libcosmic/blob/master/src/widget/menu/menu_tree.rs
[cos-dialog]: https://github.com/pop-os/libcosmic/blob/master/src/widget/dialog.rs
[cos-tabbar]: https://github.com/pop-os/libcosmic/blob/master/src/widget/tab_bar.rs
[cos-section]: https://github.com/pop-os/libcosmic/blob/master/src/widget/settings/section.rs
[cos-item]: https://github.com/pop-os/libcosmic/blob/master/src/widget/settings/item.rs
[cos-header]: https://github.com/pop-os/libcosmic/blob/master/src/widget/header_bar.rs
[cos-license]: https://github.com/pop-os/libcosmic/blob/master/LICENSE
[cin-chooser]: https://github.com/linuxmint/cinnamon/blob/master/files/usr/share/cinnamon/cinnamon-settings/bin/ChooserButtonWidgets.py
[cin-settings]: https://github.com/linuxmint/cinnamon/blob/master/files/usr/share/cinnamon/cinnamon-settings/bin/SettingsWidgets.py
[cin-licence]: https://github.com/linuxmint/cinnamon/blob/master/COPYING
[mint]: https://github.com/linuxmint/mint-themes/blob/master/src/Mint-Y/gtk-3.0/sass/_common.scss
[mint-drawing]: https://github.com/linuxmint/mint-themes/blob/master/src/Mint-Y/gtk-3.0/sass/_drawing.scss
[mint-licence]: https://github.com/linuxmint/mint-themes/blob/master/debian/copyright
[xapp-licence]: https://github.com/linuxmint/python3-xapp/blob/master/COPYING
[s76-theming]: https://system76.com/cosmic/theming
[epoch13]: https://github.com/pop-os/cosmic-epoch/releases/tag/epoch-1.3.0
[epoch112]: https://github.com/pop-os/cosmic-epoch/releases/tag/epoch-1.12.0
[cos-config]: https://github.com/pop-os/libcosmic/blob/master/cosmic-config/src/lib.rs
[cos-dbus]: https://github.com/pop-os/libcosmic/blob/master/cosmic-config/src/dbus.rs
[cos-mode]: https://github.com/pop-os/libcosmic/blob/master/cosmic-theme/src/model/mode.rs
[cos-theme]: https://github.com/pop-os/libcosmic/blob/master/cosmic-theme/src/model/theme.rs
[cos-font]: https://github.com/pop-os/libcosmic/blob/master/cosmic-theme/src/model/font.rs
[cos-tk]: https://github.com/pop-os/libcosmic/blob/master/src/config/mod.rs
[cos-app]: https://github.com/pop-os/libcosmic/blob/master/src/app/cosmic.rs
[cs-frosted]: https://github.com/pop-os/cosmic-settings/blob/master/cosmic-settings/src/pages/desktop/appearance/mod.rs
[cc-effect]: https://github.com/pop-os/cosmic-comp/blob/master/src/wayland/handlers/background_effect.rs
[cc-render]: https://github.com/pop-os/cosmic-comp/blob/master/src/backend/render/mod.rs
[csd-main]: https://github.com/pop-os/cosmic-settings-daemon/blob/master/src/main.rs
[cos-radius]: https://github.com/pop-os/cosmic-protocols/blob/main/unstable/cosmic-corner-radius-unstable-v1.xml
[iced-blur]: https://github.com/pop-os/iced/blob/master/winit/src/platform_specific/wayland/winit_window.rs
[ext-bg]: https://gitlab.freedesktop.org/wayland/wayland-protocols/-/blob/main/staging/ext-background-effect/ext-background-effect-v1.xml
[kwin-blur]: https://invent.kde.org/libraries/plasma-wayland-protocols/-/blob/master/src/protocols/blur.xml
[kwin-ext]: https://invent.kde.org/plasma/kwin/-/blob/v6.7.0/src/wayland/backgroundeffect_v1.cpp
[mutter-effect]: https://gitlab.gnome.org/GNOME/mutter/-/blob/main/src/wayland/meta-wayland-background-effect.c
[mutter-news]: https://gitlab.gnome.org/GNOME/mutter/-/raw/main/NEWS
[muffin-meson]: https://github.com/linuxmint/muffin/blob/master/src/meson.build
[sdl-video]: https://github.com/libsdl-org/SDL/blob/main/include/SDL3/SDL_video.h
[sdl-wayland]: https://wiki.libsdl.org/SDL3/README-wayland
[adw-vars]: https://gitlab.gnome.org/GNOME/libadwaita/-/blob/main/doc/css-variables.md
[adw-clamp]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/src/adw-clamp.c
[adw-prefs]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/src/adw-preferences-page.ui
[adw-split]: https://gitlab.gnome.org/GNOME/libadwaita/-/raw/main/src/adw-navigation-split-view.c
[portal-settings]: https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.Settings.html
[br-light]: https://invent.kde.org/plasma/breeze/-/blob/master/colors/BreezeLight.colors
[br-dark]: https://invent.kde.org/plasma/breeze/-/blob/master/colors/BreezeDark.colors
[pw-header]: https://invent.kde.org/plasma/plasma-workspace/-/blob/master/components/calendar/qml/MonthViewHeader.qml
[pw-days]: https://invent.kde.org/plasma/plasma-workspace/-/blob/master/components/calendar/qml/DaysCalendar.qml
[cin-applet]: https://github.com/linuxmint/cinnamon/blob/master/files/usr/share/cinnamon/applets/calendar@cinnamon.org/applet.js
[cin-grid]: https://github.com/linuxmint/cinnamon/blob/master/files/usr/share/cinnamon/applets/calendar@cinnamon.org/calendar.js
[cin-schema]: https://github.com/linuxmint/cinnamon-desktop/blob/master/schemas/org.cinnamon.desktop.interface.gschema.xml.in
[xapp-portal]: https://github.com/linuxmint/xdg-desktop-portal-xapp/blob/master/src/settings.c
[mint-colors]: https://github.com/linuxmint/mint-themes/blob/master/src/Mint-Y/gtk-3.0/sass/_colors.scss
[mint-accents]: https://github.com/linuxmint/mint-themes/blob/master/constants.py
