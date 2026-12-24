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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's ReceiveContentListener: gets content that is pasted, dropped, or sent by the keyboard.
public protocol ReceiveContentListener: AnyObject {
    /// A drag began that could be dropped here.
    func onDragStart()
    func onDragEnd()
    func onDragEnter()
    func onDragExit()
    /// Takes what it can use, and gives back the rest (nil when nothing is left) for whoever is next.
    func onReceive(_ transferableContent: TransferableContent) -> TransferableContent?
}
public extension ReceiveContentListener {
    func onDragStart() {}
    func onDragEnd() {}
    func onDragEnter() {}
    func onDragExit() {}
}
#endif
