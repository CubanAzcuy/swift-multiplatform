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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's RecomposerFrameEndSchedulingTests.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

final class RecomposerFrameEndSchedulingTests: CompositionTestCase {
    func testScheduleFrameEnd_Callback_invokesAfterMovableContentSettles() {
        let includeMovableContent = mutableStateOf(true)
        var didSettleMovableContentRemoval = false
        var didAwaitNextFrameEndResume = false

        let movableContent = movableContentOf {
            DisposableEffect(true) { { didSettleMovableContentRemoval = true } }
        }

        compose {
            if includeMovableContent.value {
                movableContent()
            } else {
                let context = rememberCompositionContext()
                SideEffect {
                    context.scheduleFrameEndCallback {
                        if !didSettleMovableContentRemoval {
                            XCTFail("awaitNextFrameEnd() resumed before MovableContent settled.")
                        }
                        didAwaitNextFrameEndResume = true
                    }
                }
            }
        }

        includeMovableContent.value = false
        XCTAssertEqual(1, advanceCount(), "Expected composition to advance exactly once")
        XCTAssertFalse(recomposer.hasPendingWork, "Recomposer should be idle")
        if !didAwaitNextFrameEndResume {
            XCTFail("awaitNextFrameEnd() didn't resume")
        }
    }

    func testScheduleFrameCallback() {
        let includeMovableContent = mutableStateOf(true)
        var didSettleMovableContentRemoval = false

        let movableContent = movableContentOf {
            DisposableEffect(true) { { didSettleMovableContentRemoval = true } }
        }

        compose {
            if includeMovableContent.value {
                movableContent()
            }
        }

        includeMovableContent.value = false
        var didResume = false
        recomposer.scheduleFrameEndCallback {
            if !didSettleMovableContentRemoval {
                XCTFail("awaitNextFrameEnd() resumed before MovableContent settled.")
            }
            didResume = true
        }

        XCTAssertFalse(didResume, "awaitNextFrameEnd() should not resume before finishing the next frame")
        XCTAssertEqual(1, advanceCount(), "Expected composition to advance exactly once")
        XCTAssertFalse(recomposer.hasPendingWork, "Recomposer should be idle")
        XCTAssertTrue(didResume, "awaitNextFrameEnd() should have resumed after advancing")
    }

    func testScheduleFrameEnd_fromACallback_waitsForTheNextFrame() {
        compose {}
        var log: [String] = []
        recomposer.scheduleFrameEndCallback {
            log.append("first")
            self.recomposer.scheduleFrameEndCallback { log.append("second") }
        }
        recomposer.performRecompose()
        XCTAssertEqual(log, ["first"])
        recomposer.cancel()
        recomposer.performRecompose()
        XCTAssertEqual(log, ["first"], "a cancelled recomposer runs none")
    }

    func testScheduleFrameEnd_whileIdle_requestsNewFrameCallback() {
        compose {}
        XCTAssertFalse(recomposer.hasPendingWork, "Recomposer should be idle")

        var requests = 0
        recomposer.onFrameRequested = { requests += 1 }
        var didResume = false
        recomposer.scheduleFrameEndCallback { didResume = true }

        XCTAssertEqual(1, requests, "a frame was asked for")
        XCTAssertTrue(recomposer.hasPendingWork, "Recomposer should have pending work after awaitNextFrameEnd() suspends")
        XCTAssertEqual(0, advanceCount(), "awaitNextFrameEnd() with no invalidations should do no work")
        XCTAssertTrue(didResume, "awaitNextFrameEnd() should have resumed after advancing")
    }

    func testScheduleFrameEnd_whileIdle_cancelFirst_requestsNewFrameCallback() {
        compose {}

        XCTAssertFalse(recomposer.hasPendingWork, "Recomposer should be idle")

        var resumed: [String] = []
        var requests = 0
        recomposer.onFrameRequested = { requests += 1 }

        let job1 = recomposer.scheduleFrameEndCallback { resumed.append("Job 1") }

        XCTAssertTrue(recomposer.hasPendingWork, "Recomposer should have pending work after awaitNextFrameEnd() suspends")

        recomposer.scheduleFrameEndCallback { resumed.append("Job 2") }

        job1.cancel()

        XCTAssertGreaterThanOrEqual(requests, 1, "a frame was asked for")
        XCTAssertTrue(recomposer.hasPendingWork, "Recomposer should have pending work after awaitNextFrameEnd() suspends")
        XCTAssertEqual(0, advanceCount(), "awaitNextFrameEnd() with no invalidations should do no work")
        XCTAssertEqual(["Job 2"], resumed, "Unexpected jobs resumed")
    }
}
