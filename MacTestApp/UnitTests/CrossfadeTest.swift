/*
 * Copyright 2019 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's CrossfadeTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

#if canImport(UIKit) || os(Android) || os(Linux)
private let First = "first", Second = "second"
private let defaultDuration: Int64 = 300

final class CrossfadeTest: XCTestCase {
    func testCrossfadeTest_showsContent() throws {
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                let showFirst = remember { mutableStateOf(true) }
                Crossfade(showFirst.value) { Text($0 ? First : Second) }
            }
            t.mainClock.advanceTimeBy(defaultDuration)
            try t.onNodeWithText(First).assertExists()
        }
    }

    func testCrossfadeTest_disposesContentOnChange() throws {
        let showFirst = mutableStateOf(true)
        var disposed = false
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                Crossfade(showFirst.value) {
                    Text($0 ? First : Second)
                    DisposableEffect(0) { { disposed = true } }
                }
            }
            t.mainClock.advanceTimeByFrame()     // Kick off the animation
            t.mainClock.advanceTimeBy(defaultDuration)
            t.runOnUiThread { showFirst.value = false }
            // Wait for content to be disposed
            try t.mainClock.advanceTimeUntil { disposed }
            try t.onNodeWithText(First).assertDoesNotExist()
            try t.onNodeWithText(Second).assertExists()
        }
    }

    func testCrossfadeTest_durationCanBeModifierUsingAnimationSpec() throws {
        let duration: Int64 = 100      // smaller than default 300
        let showFirst = mutableStateOf(true)
        var disposed = false
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                Crossfade(showFirst.value, animationSpec: tween(durationMillis: Int(duration))) {
                    Text($0 ? First : Second)
                    DisposableEffect(0) { { disposed = true } }
                }
            }
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeBy(duration)
            t.runOnUiThread { showFirst.value = false }
            t.mainClock.advanceTimeBy(duration)
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeByFrame()     // Wait for changes to propagate
            XCTAssertTrue(disposed)
        }
    }

    func testNullInitialValue() throws {
        let current = mutableStateOf(nil as String?)
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                Crossfade(current.value) { value in Text(value == nil ? First : Second) }
            }
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeBy(defaultDuration)
            try t.onNodeWithText(First).assertExists()
            try t.onNodeWithText(Second).assertDoesNotExist()
            t.runOnUiThread { current.value = "other" }
            t.mainClock.advanceTimeBy(defaultDuration)
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeByFrame()
            try t.onNodeWithText(First).assertDoesNotExist()
            try t.onNodeWithText(Second).assertExists()
        }
    }

    func testCrossfadeTest_rememberSaveableIsNotRecreatedForScreens() throws {
        let duration: Int64 = 100
        let showFirst = mutableStateOf(true)
        var counter = 1
        var counter1 = 0
        var counter2 = 0
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                let saveableStateHolder = rememberSaveableStateHolder()
                Crossfade(showFirst.value, animationSpec: tween(durationMillis: Int(duration))) { first in
                    saveableStateHolder.SaveableStateProvider(first) {
                        if first {
                            counter1 = rememberSaveable { defer { counter += 1 }; return counter }
                        } else {
                            counter2 = rememberSaveable { defer { counter += 1 }; return counter }
                        }
                    }
                }
            }
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeBy(duration)
            for first in [false, true] {     // to the second screen and back
                t.runOnUiThread { showFirst.value = first }
                t.mainClock.advanceTimeBy(duration)
                t.mainClock.advanceTimeByFrame()
                t.mainClock.advanceTimeByFrame()
            }
            XCTAssertEqual(1, counter1)
            XCTAssertEqual(2, counter2)
        }
    }

    func testCrossfadeTest_contentKey() throws {
        let targetState = mutableStateOf(1)
        var list: [Int] = []
        try runComposeUiTest { t in
            try t.setContent {
                let transition = updateTransition(targetState.value)
                let holder = rememberSaveableStateHolder()
                transition.Crossfade(contentKey: { AnyHashable($0 > 0) }) {
                    if $0 > 0 {
                        holder.SaveableStateProvider(true) {
                            let count = rememberSaveable { mutableStateOf(0) }
                            LaunchedEffect(0) { _ in
                                count.value += 1
                                list.append(count.value)
                            }
                        }
                    }
                    Box(Modifier.requiredSize(200, 200))
                }
                LaunchedEffect(0) { _ in
                    // No animation while the contentKey stays the same.
                    XCTAssertFalse(transition.isRunning)
                    targetState.value = 2
                    // In the frame itself, before it is composed, as Google's.
                    _ = try? await withFrameMillis { _ in
                        XCTAssertFalse(transition.isRunning)
                        XCTAssertEqual(transition.currentState, transition.targetState)
                        // This changes the contentKey, and so animates
                        targetState.value = -1
                    }
                    _ = try? await withFrameMillis { _ in XCTAssertTrue(transition.isRunning) }
                }
            }
            try t.waitForIdle()
            try t.runOnIdle {
                XCTAssertEqual([1], list)
                targetState.value = 1
            }
            try t.runOnIdle {
                XCTAssertEqual([1, 2], list)      // the saving worked
            }
        }
    }
}
#endif
