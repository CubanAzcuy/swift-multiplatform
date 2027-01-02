# Speed, screen by screen

The same screens built with this library ("ours") and with other toolkits, measured on 2027-01-01 at commit `f9953fc2`: release builds, three rounds with the apps taken in turn, medians. Where the rounds differed, the lowest and highest follow in brackets. Lower is better everywhere except the frame counts, which are not shown here. There is no release of this library yet.

## Which screens exist in which toolkit

| Screen | Ours | SwiftUI | Flutter | Compose Multiplatform | Google's Compose |
|---|---|---|---|---|---|
| dashboard, dashboardFull, dashboardStill | iPad, Android | iPad | iPad | iPad | Android |
| document | iPad | iPad | iPad | iPad | no |
| list, feed, markdown, tv | Android | no | no | no | Android |
| controls, fields, opening | Android | no | no | no | Android |

There is no Flutter app for Android here. Compose Multiplatform also has a desktop app with the three dashboards, which was not measured this time.

## Where this library is behind

- **SwiftUI uses far less memory** on the iPad: 13 MB against 68 MB on the dashboard, 21 MB against 78 MB on the document. SwiftUI's drawing happens in a system process, whose memory is not in either figure.
- **SwiftUI uses less time on the graphics chip**: 1.0 ms a frame against 3.1 ms on the dashboard, 1.5 ms against 3.5 ms on the document. Compose Multiplatform is also a little lower on the document (3.3 ms).
- **SwiftUI takes a little less processor time** on the two moving dashboards, counting the system's drawing process (11.3 ms against 11.6 and 11.9 ms).
- **On a still screen ours costs more than SwiftUI and Compose Multiplatform**: 0.40 ms of processor time a frame against 0.14 and 0.29 ms.
- **On the Pixel 3, Google's Compose takes less processor time on most screens at rest**: list, feed, markdown, dashboard and full dashboard, by 3 to 9%.

## Where it is ahead

- On the iPad it did the fewest processor cycles a frame on all three moving screens. Cycles count work; milliseconds also depend on the clock speed the system chose, which is why the two do not always rank alike.
- On the iPad it uses less memory than Compose Multiplatform and Flutter.
- On the Pixel 3 it uses less memory than Google's Compose on the three dashboards, the TV page, controls and opening, and about the same on the others.

No screen had late frames worth the name on the Pixel 3.

## iPad

### iPad Air (4th generation): dashboard

A dashboard of cards in which only the charts move.

| Stack | Version | Processor work (million cycles) | Graphics time app+system (ms) | Processor ms, app | Processor ms, app+system | Memory (MB) |
|---|---|---|---|---|---|---|
| Ours | f9953fc2, Xcode 27.3, iPadOS 26.6.1 | 4.0 (4.0–4.1) | 3.1 | 6.6 (6.5–6.8) | 11.6 (11.4–12.0) | 68 |
| SwiftUI | iPadOS 26.6.1, Xcode 27.3 | 6.8 | 1.0 | 6.9 | 11.3 (11.3–11.4) | 13 (12–13) |
| Flutter | Flutter 3.50.4, Dart 3.14.4 | 6.8 (6.7–6.9) | 4.7 (4.5–4.7) | 5.9 (5.8–5.9) | 13.0 (12.8–13.3) | 128 (128–130) |
| Compose Multiplatform | 1.13.0, Kotlin 2.4.20 | 11.0 (10.9–11.1) | 3.1 | 7.2 (7.1–7.2) | 12.3 (12.2–12.3) | 80 |

### iPad Air (4th generation): dashboardFull

The same dashboard with every card built again each frame.

| Stack | Version | Processor work (million cycles) | Graphics time app+system (ms) | Processor ms, app | Processor ms, app+system | Memory (MB) |
|---|---|---|---|---|---|---|
| Ours | f9953fc2, Xcode 27.3, iPadOS 26.6.1 | 5.4 (5.4–5.5) | 3.1 | 7.1 (7.0–7.1) | 11.9 (11.7–11.9) | 68 (67–68) |
| SwiftUI | iPadOS 26.6.1, Xcode 27.3 | 7.1 | 1.0 | 6.8 (6.8–7.0) | 11.3 (11.2–11.4) | 13 (12–13) |
| Flutter | Flutter 3.50.4, Dart 3.14.4 | 8.8 (8.6–9.2) | 3.7 (3.7–3.8) | 7.2 (7.1–7.2) | 14.3 (14.2–14.4) | 129 (127–130) |
| Compose Multiplatform | 1.13.0, Kotlin 2.4.20 | 10.7 (10.6–10.9) | 3.1 | 7.1 (7.1–7.2) | 12.2 (12.2–12.3) | 80 |

### iPad Air (4th generation): dashboardStill

300 cards and nothing moving. This is what each costs to stand there.

| Stack | Version | Processor ms, app | Memory (MB) |
|---|---|---|---|
| Ours | f9953fc2, Xcode 27.3, iPadOS 26.6.1 | 0.40 (0.39–0.40) | 29 |
| SwiftUI | iPadOS 26.6.1, Xcode 27.3 | 0.14 | 13 |
| Flutter | Flutter 3.50.4, Dart 3.14.4 | 2.88 (2.77–2.91) | 130 |
| Compose Multiplatform | 1.13.0, Kotlin 2.4.20 | 0.29 | 39 |

### iPad Air (4th generation): document

A long formatted document (1980 blocks, 299,095 characters, the same in all four) that scrolls itself at 360 points a second.

| Stack | Version | Processor work (million cycles) | Graphics time app+system (ms) | Processor ms, app | Processor ms, app+system | Memory (MB) |
|---|---|---|---|---|---|---|
| Ours | f9953fc2, Xcode 27.3, iPadOS 26.6.1 | 2.4 | 3.5 (3.4–3.5) | 4.0 | 9.1 (8.9–9.2) | 78 |
| SwiftUI | iPadOS 26.6.1, Xcode 27.3 | 3.0 | 1.5 | 4.7 | 9.5 | 21 (20–21) |
| Flutter | Flutter 3.50.4, Dart 3.14.4 | 4.8 | 4.1 (4.0–4.1) | 4.1 (4.1–4.5) | 11.1 (11.0–11.4) | 131 (131–132) |
| Compose Multiplatform | 1.13.0, Kotlin 2.4.20 | 3.7 | 3.3 (3.2–3.3) | 5.7 | 12.9 (12.9–13.0) | 92 |

## Android phone

### Pixel 3: list

A list of contacts with a native text field in it.

At rest:

| Stack | Version | Processor work (million cycles) | Graphics, median frame (ms) | Processor ms | Late frames (%) | Memory (MB, PSS) |
|---|---|---|---|---|---|---|
| Ours | f9953fc2, Android 14 | 4.8 (4.6–5.0) | 2 (2–3) | 5.8 (5.6–6.1) | 0.0 | 60 (60–61) |
| Google's Compose | Compose 1.13.1, Kotlin 2.4.20, Android 14 | 4.5 (4.4–4.9) | 3 | 5.4 (5.3–5.7) | 0.0 | 61 (61–64) |

Swiped up and down:

| Stack | Version | Processor work (million cycles) | Graphics, median frame (ms) | Processor ms | Late frames (%) |
|---|---|---|---|---|---|
| Ours | f9953fc2, Android 14 | 11.0 (10.9–11.0) | 2 | 5.3 (5.3–5.4) | 0.0 |
| Google's Compose | Compose 1.13.1, Kotlin 2.4.20, Android 14 | 11.6 (11.2–11.8) | 2 (2–5) | 5.6 (5.4–5.7) | 0.0 (0.0–0.3) |

| Ours | Google's Compose |
|---|---|
| <img src="benchmarks/phone-list-ours.jpg" width="260" alt="Ours"> | <img src="benchmarks/phone-list-google.jpg" width="260" alt="Google's Compose"> |

### Pixel 3: feed

Cards with shadows, gradients, charts and sideways rows.

At rest:

| Stack | Version | Processor work (million cycles) | Graphics, median frame (ms) | Processor ms | Late frames (%) | Memory (MB, PSS) |
|---|---|---|---|---|---|---|
| Ours | f9953fc2, Android 14 | 5.4 | 4 | 6.6 (6.5–6.6) | 0.0 | 61 (60–61) |
| Google's Compose | Compose 1.13.1, Kotlin 2.4.20, Android 14 | 5.0 (5.0–5.1) | 4 (4–5) | 6.1 (6.0–6.2) | 0.0 | 62 |

Swiped up and down:

| Stack | Version | Processor work (million cycles) | Graphics, median frame (ms) | Processor ms | Late frames (%) |
|---|---|---|---|---|---|
| Ours | f9953fc2, Android 14 | 11.6 (11.4–11.6) | 4 (4–6) | 5.6 (5.5–5.6) | 0.0 (0.0–0.3) |
| Google's Compose | Compose 1.13.1, Kotlin 2.4.20, Android 14 | 11.1 (11.1–11.2) | 4 | 5.4 (5.3–5.4) | 0.0 |

| Ours | Google's Compose |
|---|---|
| <img src="benchmarks/phone-feed-ours.jpg" width="260" alt="Ours"> | <img src="benchmarks/phone-feed-google.jpg" width="260" alt="Google's Compose"> |

### Pixel 3: markdown

A long formatted file.

At rest:

| Stack | Version | Processor work (million cycles) | Graphics, median frame (ms) | Processor ms | Late frames (%) | Memory (MB, PSS) |
|---|---|---|---|---|---|---|
| Ours | f9953fc2, Android 14 | 5.7 (5.3–5.8) | 3 | 6.9 (6.5–7.0) | 0.0 | 63 |
| Google's Compose | Compose 1.13.1, Kotlin 2.4.20, Android 14 | 5.4 (5.2–5.4) | 3 | 6.5 (6.2–6.5) | 0.0 | 64 |

Swiped up and down:

| Stack | Version | Processor work (million cycles) | Graphics, median frame (ms) | Processor ms | Late frames (%) |
|---|---|---|---|---|---|
| Ours | f9953fc2, Android 14 | 11.1 | 2 | 5.4 (5.3–5.4) | 0.0 |
| Google's Compose | Compose 1.13.1, Kotlin 2.4.20, Android 14 | 11.6 (11.4–11.6) | 2 | 5.6 (5.5–5.6) | 0.0 |

| Ours | Google's Compose |
|---|---|
| <img src="benchmarks/phone-markdown-ours.jpg" width="260" alt="Ours"> | <img src="benchmarks/phone-markdown-google.jpg" width="260" alt="Google's Compose"> |

### Pixel 3: dashboard

The same dashboard as on the iPad: only the charts move.

| Stack | Version | Processor work (million cycles) | Graphics, median frame (ms) | Processor ms | Late frames (%) | Memory (MB, PSS) |
|---|---|---|---|---|---|---|
| Ours | f9953fc2, Android 14 | 10.2 (10.0–10.4) | 3 | 11.9 (11.8–12.1) | 0.0 | 59 |
| Google's Compose | Compose 1.13.1, Kotlin 2.4.20, Android 14 | 11.2 (11.1–11.2) | 3 | 11.5 (11.4–12.0) | 0.0 | 82 (82–83) |

| Ours | Google's Compose |
|---|---|
| <img src="benchmarks/phone-dashboard-ours.jpg" width="260" alt="Ours"> | <img src="benchmarks/phone-dashboard-google.jpg" width="260" alt="Google's Compose"> |

### Pixel 3: dashboardFull

Every card built again each frame.

| Stack | Version | Processor work (million cycles) | Graphics, median frame (ms) | Processor ms | Late frames (%) | Memory (MB, PSS) |
|---|---|---|---|---|---|---|
| Ours | f9953fc2, Android 14 | 11.7 (11.4–11.8) | 3 | 12.9 (12.7–12.9) | 0.0 | 59 |
| Google's Compose | Compose 1.13.1, Kotlin 2.4.20, Android 14 | 11.6 (11.5–11.8) | 3 | 11.8 (11.7–12.1) | 0.0 | 86 (86–87) |

| Ours | Google's Compose |
|---|---|
| <img src="benchmarks/phone-dashboardFull-ours.jpg" width="260" alt="Ours"> | <img src="benchmarks/phone-dashboardFull-google.jpg" width="260" alt="Google's Compose"> |

### Pixel 3: dashboardStill

300 cards and nothing moving.

| Stack | Version | Memory (MB, PSS) |
|---|---|---|
| Ours | f9953fc2, Android 14 | 37 |
| Google's Compose | Compose 1.13.1, Kotlin 2.4.20, Android 14 | 56 |

| Ours | Google's Compose |
|---|---|
| <img src="benchmarks/phone-dashboardStill-ours.jpg" width="260" alt="Ours"> | <img src="benchmarks/phone-dashboardStill-google.jpg" width="260" alt="Google's Compose"> |

### Pixel 3: tv

The TV page, driven by the remote keys, run here on the phone.

| Stack | Version | Processor work (million cycles) | Graphics, median frame (ms) | Processor ms | Late frames (%) | Memory (MB, PSS) |
|---|---|---|---|---|---|---|
| Ours | f9953fc2, Android 14 | 7.3 (7.2–7.4) | 4 (3–4) | 8.8 (8.5–8.9) | 0.0 | 73 (73–74) |
| Google's Compose | Compose 1.13.1, Kotlin 2.4.20, Android 14 | 7.4 (7.2–7.4) | 4 | 8.9 (8.7–9.0) | 0.0 | 80 (80–83) |

| Ours | Google's Compose |
|---|---|
| <img src="benchmarks/phone-tv-ours.jpg" width="260" alt="Ours"> | <img src="benchmarks/phone-tv-google.jpg" width="260" alt="Google's Compose"> |

## Screens with no speed numbers

These exist for accessibility, typing and opening checks. Nothing moves on them, so only memory is measured.

### Pixel 3: controls

One of each control a screen reader has to name.

| Stack | Version | Memory (MB, PSS) |
|---|---|---|
| Ours | f9953fc2, Android 14 | 36 |
| Google's Compose | Compose 1.13.1, Kotlin 2.4.20, Android 14 | 54 (54–55) |

| Ours | Google's Compose |
|---|---|
| <img src="benchmarks/phone-controls-ours.jpg" width="260" alt="Ours"> | <img src="benchmarks/phone-controls-google.jpg" width="260" alt="Google's Compose"> |

### Pixel 3: fields

Text fields of several kinds.

| Stack | Version | Memory (MB, PSS) |
|---|---|---|
| Ours | f9953fc2, Android 14 | 57 |
| Google's Compose | Compose 1.13.1, Kotlin 2.4.20, Android 14 | 57 |

| Ours | Google's Compose |
|---|---|
| <img src="benchmarks/phone-fields-ours.jpg" width="260" alt="Ours"> | <img src="benchmarks/phone-fields-google.jpg" width="260" alt="Google's Compose"> |

### Pixel 3: opening

Dialogs with pickers, sheets and menus, as first shown.

| Stack | Version | Memory (MB, PSS) |
|---|---|---|
| Ours | f9953fc2, Android 14 | 44 |
| Google's Compose | Compose 1.13.1, Kotlin 2.4.20, Android 14 | 61 |

| Ours | Google's Compose |
|---|---|
| <img src="benchmarks/phone-opening-ours.jpg" width="260" alt="Ours"> | <img src="benchmarks/phone-opening-google.jpg" width="260" alt="Google's Compose"> |

## Devices and versions

- iPad Air (4th generation), iPadOS 26.6.1.
- Pixel 3, Android 14.
- Xcode 27.3, Swift 6.4.4.
- Flutter 3.50.4, Dart 3.14.4.
- Compose Multiplatform 1.13.0, Kotlin 2.4.20.
- Google's Compose foundation 1.13.1, Kotlin 2.4.20.

## How the numbers are taken

- **iPad:** each app is launched on one page, warms up, and reports frames, processor time, cycles and instructions over 10 seconds. Instruments' Activity Monitor then gives memory and the processor time of the system's drawing process (`backboardd`), and Metal System Trace the time on the graphics chip. "app+system" adds the app and that process.
- **Pixel 3:** `simpleperf` counts the whole app for 5 seconds, `gfxinfo` gives frames and graphics time, `meminfo` memory (PSS).
- Figures are per frame. Late frames are those `gfxinfo` calls janky.

## Running it again

The scripts are in [`Platforms/Android/MiniApp/bench/speed`](../Platforms/Android/MiniApp/bench/speed). You need Xcode, XcodeGen, Flutter, the Android SDK, a Swift toolchain with the Android SDK for Swift, and Python 3 (Pillow for the pictures). The iPad projects name a development team; change it to yours.

```sh
cd Platforms/Android/MiniApp/bench/speed
./build.sh OUT                  # release builds of every app
./ipad.sh OUT <iPad UDID>       # about 70 minutes; keep the iPad unlocked
./shots.sh OUT <iPad UDID>      # iPad screenshots; first turn on Settings > Developer > Enable UI Automation
./phone.sh OUT <adb serial>     # keep the phone unlocked and cool
python3 report.py OUT           # the tables
python3 pictures.py OUT ../../../../../docs/benchmarks
```
