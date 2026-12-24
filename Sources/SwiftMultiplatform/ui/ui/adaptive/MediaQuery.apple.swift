/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: the same answers from Apple's systems.
#if canImport(UIKit)
import UIKit
import GameController
import AVFoundation
import SwiftMultiplatformRuntime

/// Counts the keyboards, mice and controllers that come and go, for what reads them.
private final class ConnectedDevices {
    static let shared = ConnectedDevices()
    let changes = mutableStateOf(0)
    private init() {
        for n in [Notification.Name.GCKeyboardDidConnect, .GCKeyboardDidDisconnect, .GCMouseDidConnect, .GCMouseDidDisconnect, .GCControllerDidConnect, .GCControllerDidDisconnect] {
            NotificationCenter.default.addObserver(forName: n, object: nil, queue: .main) { [changes] _ in changes.value += 1 }
        }
    }
}

extension DeviceMediaScope {
    var isImeVisible: Bool { insets.imeVisible.value }
    var hasPhysicalKeyboard: Bool {
        #if targetEnvironment(macCatalyst)
        return true
        #else
        _ = ConnectedDevices.shared.changes.value
        return GCKeyboard.coalesced != nil
        #endif
    }
    var pointerPrecision: PointerPrecision {
        #if targetEnvironment(macCatalyst)
        return .Fine
        #else
        _ = ConnectedDevices.shared.changes.value
        #if os(tvOS)
        return .Blunt
        #else
        return GCMouse.current != nil ? .Fine : .Coarse
        #endif
        #endif
    }
    #if os(tvOS)
    var hasMicrophone: Bool { false }
    var hasCamera: Bool { false }
    var viewingDistance: ViewingDistance { .Far }
    #else
    var hasMicrophone: Bool { AVAudioSession.sharedInstance().isInputAvailable }
    var hasCamera: Bool { AVCaptureDevice.default(for: .video) != nil }
    var viewingDistance: ViewingDistance { .Near }
    #endif
}
#endif
