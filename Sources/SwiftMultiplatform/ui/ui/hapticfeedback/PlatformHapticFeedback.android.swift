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

// Modified for SwiftMultiplatform: translated to Swift. The constants' replacements on older versions are in Kotlin.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// The raw values are Android's HapticFeedbackConstants.
public enum HapticFeedbackType: Int {
    case longPress = 0, virtualKey = 1, keyboardTap = 3, contextClick = 6, textHandleMove = 9, gestureEnd = 13, confirm = 16, reject = 17
    case toggleOn = 21, toggleOff = 22, gestureThresholdActivate = 23, segmentTick = 26, segmentFrequentTick = 27
    public static let LongPress = HapticFeedbackType.longPress, TextHandleMove = HapticFeedbackType.textHandleMove
    public static let Confirm = HapticFeedbackType.confirm, Reject = HapticFeedbackType.reject
}

struct PlatformHapticFeedback: HapticFeedback, Equatable {
    weak var view: ComposeView?
    static func == (a: Self, b: Self) -> Bool { a.view === b.view }        // the root provides a new one each pass: unequal, everything below would run
    func performHapticFeedback(_ type: HapticFeedbackType) { view?.ime(.haptic, type.rawValue) }
}
#endif
