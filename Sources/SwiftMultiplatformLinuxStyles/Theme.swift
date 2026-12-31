/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: the theme around an app's content. It takes the running desktop's look, follows the user's
// settings while the app runs, and lets the app fix one look.
#if os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

public let LocalLinuxLook = compositionLocalOf { LinuxLook(LinuxAppearance()) }

/// The look of the desktop the app runs on. `style` and `dark` fix it instead. `blurBehind` is for a window that can ask the
/// compositor to blur what is behind it; no window here does yet, so everything is drawn solid.
@Composable
public func LinuxTheme(style: LinuxStyle? = nil, dark: Bool? = nil, blurBehind: Bool = false, content: @escaping () -> Void) {
    let chosen = style ?? LinuxStyle.forDesktop(DesktopSettings.desktop)
    let read = remember(chosen) { mutableStateOf(DesktopSettings.read(chosen)) }
    LaunchedEffect(chosen) { _ in
        let monitor = PortalMonitor()
        defer { monitor.stop() }
        var stamp = DesktopSettings.stamp()
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            let now = DesktopSettings.stamp(), signalled = monitor.changed()
            if now == stamp && !signalled { continue }
            stamp = now
            let next = await Task.detached { DesktopSettings.read(chosen) }.value
            if next != read.value { read.value = next }
        }
    }
    CompositionLocalProvider(LocalLinuxLook.provides(LinuxLook(read.value, dark: dark, blurBehind: blurBehind))) { content() }
}
#endif
