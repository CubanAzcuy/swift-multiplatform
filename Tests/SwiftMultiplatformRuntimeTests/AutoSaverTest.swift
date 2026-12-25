/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's AutoSaverTest.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

final class AutoSaverTest: XCTestCase {
    func testSimpleSave() {
        let saver: Saver<Int, Int> = autoSaver()

        XCTAssertEqual(saver.save(2, in: allowingScope), 2)
    }
}

struct TestSaverScope: SaverScope {
    let allows: (Any) -> Bool
    func canBeSaved(_ value: Any) -> Bool { allows(value) }
}

let allowingScope = TestSaverScope { _ in true }

let disallowingScope = TestSaverScope { _ in false }
