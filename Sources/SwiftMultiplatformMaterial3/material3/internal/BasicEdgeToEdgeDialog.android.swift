/*
 * Copyright 2024 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift. On Linux the dialog is a layer over the app's own view rather than a window, so a
// secure one secures the whole window while it is open, and both system bars take the status bar's icon colour.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// A window over the whole screen, without a scrim of its own. `lightStatusBars` is Android's sense: dark icons.
func BasicEdgeToEdgeDialog(_ onDismissRequest: @escaping () -> Void, _ properties: DialogProperties = DialogProperties(), lightStatusBars: Bool, lightNavigationBars: Bool,
                           _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping () -> Void) {
    let key = siteKey(file, line, column)
    guard let c = Composer.current else { return }
    _ = c.rememberImpl(key &+ 1, keys: []) { OverlayMarker() }
    var spec = OverlaySpec(kind: .fullscreen, onDismissRequest: c.rememberCallback(key &+ 2, onDismissRequest), dismissOnClickOutside: false,
                           dismissOnBackPress: properties.dismissOnBackPress, focusable: true)
    // A window of its own takes Back for what is in it, as a dialog's dispatcher does.
    let back = c.rememberImpl(key &+ 3, keys: []) { BackDispatcher() }
    spec.back = back
    spec.window = AndroidWindowAttributes(properties)
    spec.window.darkStatusBarIcons = lightStatusBars; spec.window.darkNavigationBarIcons = lightNavigationBars
    emitNode(key, .box(.topStart), update: { $0.setOverlay(spec); $0.setModifier(Modifier.empty.secureWindow(properties.securePolicy).semantics { $0.dialog() }) }, content: {
        CompositionLocalProvider(LocalBackDispatcher.provides(back)) {
            #if !os(Android)      // Android: the dialog's own window has them
            SystemBarIcons(dark: lightStatusBars)
            #else
            // The dialog's window has insets of its own.
            if let view = LocalView.current { return CompositionLocalProvider(LocalWindowInsetsHolder.provides(view.dialogInsets), content: content) }
            #endif
            content()
        }
    })
}

/// The dialog's own system bar icons, given back when it closes.
private func SystemBarIcons(dark: Bool) {
    let view = LocalView.current, appIsDark = isSystemInDarkTheme()
    DisposableEffect(dark) {
        let before = view?.darkSystemBarIcons
        view?.setDarkSystemBarIcons(dark)
        return { view?.setDarkSystemBarIcons(before ?? !appIsDark) }
    }
}
#endif
