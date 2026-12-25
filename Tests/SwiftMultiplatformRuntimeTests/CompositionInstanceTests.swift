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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's CompositionInstanceTests.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

final class CompositionInstanceTests: CompositionTestCase {
    private func composeInspected(_ content: @escaping () -> Void) -> InspectionTables {
        let table = InspectionTables()
        compose {
            CompositionLocalProvider(LocalInspectionTables.provides(table)) { content() }
        }
        return table
    }

    func testCanFindACompositionInstance() {
        let table = composeInspected { TestSubcomposition { Text("Some value") } }

        XCTAssertEqual(1, table.tables.count)
        XCTAssertNotNil(table.tables.first?.findCompositionInstance())
    }

    func testCanFindContextGroup() {
        let table = composeInspected { TestSubcomposition { Text("Some value") } }

        let instance = table.tables.first?.findCompositionInstance()
        XCTAssertNotNil(instance)
        XCTAssertNotNil(instance?.findContextGroup())
    }

    func testCanFindParentInstance() {
        let table = composeInspected {
            TestSubcomposition {
                TestSubcomposition { TestSubcomposition { Text("Some value") } }
            }
        }

        XCTAssertEqual(3, table.tables.count)

        // Find the root (which will not be in the table)
        func findRootOf(_ data: any CompositionData) -> any CompositionData {
            guard let parent = data.findCompositionInstance()?.parent else { return data }
            return findRootOf(parent.data)
        }
        func id(_ data: any CompositionData) -> ObjectIdentifier? { (data as? Composition).map(ObjectIdentifier.init) }

        guard let first = table.tables.first else { return XCTFail() }
        let root = findRootOf(first)

        // Verify that the instance and its parents (not the root) are in the table
        func verify(_ data: any CompositionData) {
            if id(data) != id(root) {
                XCTAssertTrue(table.tables.contains { id($0) == id(data) })
                if let parent = data.findCompositionInstance()?.parent { verify(parent.data) }
            }
        }

        for instance in table.tables {
            XCTAssertEqual(id(root), id(findRootOf(instance)))
            verify(instance)
        }
    }

    func testCanFindParentNotInFirstPosition() {
        let table = composeInspected {
            Text("Some value")
            Text("Some value")
            Text("Some value")
            TestSubcomposition { Text("Some value") }
        }
        let instance = table.tables.first?.findCompositionInstance()
        XCTAssertNotNil(instance)
        XCTAssertNotNil(instance?.findContextGroup())
    }

    func testContextGroupIsInParent() {
        let table = composeInspected { TestSubcomposition { Text("Some value") } }
        guard let instance = table.tables.first?.findCompositionInstance(),
              let contextGroup = instance.findContextGroup(),
              let parentData = instance.parent?.data,
              let identity = contextGroup.identity else { return XCTFail() }
        let foundGroup = parentData.find(identity)
        XCTAssertNotNil(foundGroup)
        XCTAssertTrue(identity === foundGroup?.identity)

        var map: [ObjectIdentifier: CompositionGroup] = [:]
        func addToMap(_ group: CompositionGroup) {
            if let groupIdentity = group.identity { map[ObjectIdentifier(groupIdentity)] = group }
            group.compositionGroups.forEach(addToMap)
        }
        parentData.compositionGroups.forEach(addToMap)

        XCTAssertNotNil(map[ObjectIdentifier(identity)])
    }
}
