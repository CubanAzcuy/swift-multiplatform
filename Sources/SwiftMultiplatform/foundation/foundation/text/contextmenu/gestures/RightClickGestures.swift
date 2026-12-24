/*
 * Copyright 2025 The Android Open Source Project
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
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

extension PointerInputScope {
    func onRightClickDown(_ onDown: @escaping (CGPoint) -> Void) async throws {
        try await awaitEachGesture { s in
            var event: PointerEvent
            repeat { event = try await s.awaitPointerEvent() } while !(event.buttons.isSecondaryPressed && event.changes.allSatisfy { $0.changedToDown })
            let down = event.changes[0]
            down.consume()
            assumeMainActor { onDown(down.position) }
            try await s.waitForUpOrCancellation()?.consume()
        }
    }
}
#endif
