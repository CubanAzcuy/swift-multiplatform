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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's MapSaverTest.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

final class MapSaverTest: XCTestCase {
    func testSimpleSaveAndRestore() throws {
        let original = SaverUser(name: "John", age: 30)
        let saved = try XCTUnwrap(userSaver.save(original, in: allowingScope))

        XCTAssertEqual(userSaver.restore(saved), original)
    }

    func testNullableMapItemsAreSupported() throws {
        let original = NullableUser(name: nil, age: 30)
        let saved = try XCTUnwrap(nullableUserSaver.save(original, in: allowingScope))

        XCTAssertEqual(nullableUserSaver.restore(saved), original)
    }

    func testNullableTypeIsSupported() throws {
        let saved = try XCTUnwrap(nullableUserSaver.save(nil, in: allowingScope))

        XCTAssertEqual(nullableUserSaver.restore(saved), NullableUser(name: nil, age: nil))
    }
}

// Left out:
// - exceptionWhenAllItemsCantBeSaved, exceptionWhenOneValueCantBeSaved: the error is a Swift precondition, which ends the process;
//   no test can catch it. On Apple's platforms there is none on purpose: the map is left out when the screen is saved.

private struct SaverUser: Equatable { let name: String, age: Int }

private let userSaver: Saver<SaverUser, [String: Any]> = mapSaver(
    save: { (user: SaverUser) in ["Name": user.name, "Age": user.age] },
    restore: { SaverUser(name: $0["Name"] as! String, age: $0["Age"] as! Int) })

private struct NullableUser: Equatable { let name: String?, age: Int? }

private let nullableUserSaver: Saver<NullableUser?, [String: Any]> = mapSaver(
    save: { (user: NullableUser?) in ["Name": user?.name as Any, "Age": user?.age as Any] },
    restore: { NullableUser(name: $0["Name"] as? String, age: $0["Age"] as? Int) })
