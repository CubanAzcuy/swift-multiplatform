/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: WindowState.desktop.kt and WindowPlacement.desktop.kt in Swift. The position is the desktop's.
#if os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

public enum WindowPlacement { case Floating, Maximized, Fullscreen }

/// The window's place and size, to read and to change. Sizes are dp.
public final class WindowState {
    private let placementState: MutableState<WindowPlacement>, minimizedState: MutableState<Bool>
    private let widthState: MutableState<CGFloat>, heightState: MutableState<CGFloat>
    public var placement: WindowPlacement { get { placementState.value } set { placementState.value = newValue } }
    public var isMinimized: Bool { get { minimizedState.value } set { minimizedState.value = newValue } }
    public var size: CGSize {
        get { CGSize(width: widthState.value, height: heightState.value) }
        set { widthState.value = newValue.width; heightState.value = newValue.height }
    }
    public init(placement: WindowPlacement = .Floating, isMinimized: Bool = false, size: CGSize = CGSize(width: 800, height: 600)) {
        placementState = mutableStateOf(placement)
        minimizedState = mutableStateOf(isMinimized)
        widthState = mutableStateOf(size.width)
        heightState = mutableStateOf(size.height)
    }
}
#endif
