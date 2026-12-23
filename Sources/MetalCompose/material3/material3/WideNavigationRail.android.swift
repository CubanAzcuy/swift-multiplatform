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
// Modified for MetalCompose: translated to Swift as a layer in the same view. Not here yet: predictive back progress, the secure flag and the system bar icon colours.
#if os(Android)
import ComposeFoundation
import MetalComposeRuntime

public struct ModalWideNavigationRailProperties: Equatable {
    public var shouldDismissOnBackPress: Bool
    public init(shouldDismissOnBackPress: Bool = true) { self.shouldDismissOnBackPress = shouldDismissOnBackPress }
}

/// The layer over the whole screen. Back goes to `onDismissRequest`; the scrim handles taps.
func ModalWideNavigationRailDialog(_ onDismissRequest: @escaping () -> Void, _ properties: ModalWideNavigationRailProperties,
                                   _ file: StaticString, _ line: UInt, _ column: UInt, _ content: () -> Void) {
    let key = siteKey(file, line, column)
    guard let c = Composer.current else { return }
    _ = c.rememberImpl(key &+ 1, keys: []) { OverlayMarker() }
    let spec = OverlaySpec(kind: .fullscreen, onDismissRequest: c.rememberCallback(key &+ 2, onDismissRequest), dismissOnClickOutside: false, dismissOnBackPress: properties.shouldDismissOnBackPress, focusable: true)
    emitNode(key, .box(.topStart), update: { $0.setOverlay(spec) }, content: content)
}
#endif
