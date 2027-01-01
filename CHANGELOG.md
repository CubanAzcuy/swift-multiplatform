# Changelog

Versions are named after the version of Compose they follow: `1.13.1-beta.2026.12.1` is Compose 1.13.1, a beta, first cut of December 2026.

## Not released yet

- `ContextMenu` around something clickable opens on a long press, as on iOS, and does not click it.
- Linux follows more of the desktop: text takes its interface font, KDE's font size sets the text size, and `dynamicLightColorScheme()` is made from its accent colour. File dialogs (`LinuxDesktop.shared.openFiles`, `saveFile`, `chooseFolder`) and notifications (`notify`) are the desktop's own.
- Linux: screen readers (Orca) read the window over AT-SPI2, through AccessKit, when pkg-config finds it (`Tools/get-accesskit.sh`). Not tried with Orca yet.
- Picture tests on Android: `assertAgainstGolden` compares with `__goldens__/<name>.android.png`; `swift-multiplatform android test` runs them.
- `Modifier.placeholder` for loading content, on Android, Linux and Apple, after compose-placeholder; `Redacted` on Android and Linux too.
- Mac: the wheel and the touchpad scroll as on a desktop: 10 points a line with the system's acceleration, the system's momentum, a rubber band for the touchpad only.
- Follows Compose 1.13.1, Material 3 1.5.0 and Material 3 adaptive 1.3.0, compared file by file.
