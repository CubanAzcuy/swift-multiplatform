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
// Modified for SwiftMultiplatform: translated to Swift as a layer in the same view.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

public struct ModalWideNavigationRailProperties: Equatable {
    public var securePolicy: SecureFlagPolicy
    public var shouldDismissOnBackPress: Bool
    public init(securePolicy: SecureFlagPolicy = .inherit, shouldDismissOnBackPress: Bool = true) {
        self.securePolicy = securePolicy; self.shouldDismissOnBackPress = shouldDismissOnBackPress
    }
}

/// The layer over the whole screen. Back goes to `onDismissRequest`; the scrim handles taps.
func ModalWideNavigationRailDialog(_ onDismissRequest: @escaping () -> Void, _ properties: ModalWideNavigationRailProperties,
                                   _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping () -> Void) {
    let light = !isSystemInDarkTheme()
    BasicEdgeToEdgeDialog(onDismissRequest, DialogProperties(dismissOnBackPress: properties.shouldDismissOnBackPress, securePolicy: properties.securePolicy),
                          lightStatusBars: light, lightNavigationBars: light, file, line, column) {
        Box(Modifier.empty.semantics { $0.dialog() }, content: content)
    }
}
#endif
