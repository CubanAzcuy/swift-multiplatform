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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's ListSaverTest.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

final class ListSaverTest: XCTestCase {
    func testSimpleSaveAndRestore() throws {
        let original = SaverSize(x: 2, y: 3)
        let saved = try XCTUnwrap(sizeSaver.save(original, in: allowingScope))

        XCTAssertEqual(sizeSaver.restore(saved), original)
    }

    func testCustomListIsTransformedToArrayList() {
        let saver: Saver<SnapshotStateList<String>, [Any]> = listSaver(save: { (list: SnapshotStateList<String>) in list.toList() }, restore: { _ in nil })
        let scopeAllowingOnlyArrayListAndString = TestSaverScope { $0 is [Any] || $0 is String }

        let stateList = mutableStateListOf("One", "Two")
        let savedList = saver.save(stateList, in: scopeAllowingOnlyArrayListAndString)
        XCTAssertEqual(savedList as? [String], ["One", "Two"])
    }

    func testNullableListItemsAreSupported() throws {
        let original = NullableSize(x: nil, y: 3)
        let saved = try XCTUnwrap(nullableSizeSaver.save(original, in: allowingScope))

        XCTAssertEqual(nullableSizeSaver.restore(saved), original)
    }

    func testNullableTypeIsSupported() throws {
        let saved = try XCTUnwrap(nullableSizeSaver.save(nil, in: allowingScope))

        XCTAssertEqual(nullableSizeSaver.restore(saved), NullableSize(x: nil, y: nil))
    }
}

// Left out:
// - exceptionWhenAllItemsCantBeSaved: the error is a Swift precondition, which ends the process; no test can catch it. On Apple's
//   platforms there is none on purpose: the list is left out when the screen is saved.

private struct SaverSize: Equatable { let x: Int, y: Int }

private struct NullableSize: Equatable { let x: Int?, y: Int? }

private let sizeSaver: Saver<SaverSize, [Any]> =
    listSaver(save: { (size: SaverSize) in [size.x, size.y] }, restore: { SaverSize(x: $0[0] as! Int, y: $0[1] as! Int) })

private let nullableSizeSaver: Saver<NullableSize?, [Any]> = listSaver(
    save: { (size: NullableSize?) in [size?.x as Any, size?.y as Any] },
    restore: { NullableSize(x: $0[0] as? Int, y: $0[1] as? Int) })
