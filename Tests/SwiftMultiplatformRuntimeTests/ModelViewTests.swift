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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's ModelViewTests.kt.
import XCTest
@testable import SwiftMultiplatformRuntime

let PRESIDENT_NAME_1 = "George Washington"
let PRESIDENT_AGE_1 = 57
let PRESIDENT_NAME_16 = "Abraham Lincoln"
let PRESIDENT_AGE_16 = 52

final class Person: Hashable {
    private let nameState: MutableState<String>, ageState: MutableState<Int>
    var name: String { get { nameState.value } set { nameState.value = newValue } }
    var age: Int { get { ageState.value } set { ageState.value = newValue } }
    init(_ name: String, _ age: Int) { nameState = mutableStateOf(name); ageState = mutableStateOf(age) }
    static func == (a: Person, b: Person) -> Bool { a === b }
    func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
}

final class ModelViewTests: CompositionTestCase {
    func testModelView_Simple() {
        compose { Text("Hello world!") }

        validate { $0.Text("Hello world!") }
    }

    func testModelView_Simple_Recompose() {
        compose { Text("Hello world!") }

        validate { $0.Text("Hello world!") }

        expectNoChanges()

        validate { $0.Text("Hello world!") }
    }

    func testModelView_PersonModel() {
        let president = Person(PRESIDENT_NAME_1, PRESIDENT_AGE_1)

        compose {
            Text(president.name)
            Text("\(president.age)")
        }

        func check() {
            validate { v in
                v.Text(president.name)
                v.Text("\(president.age)")
            }
        }
        check()

        president.name = PRESIDENT_NAME_16
        president.age = PRESIDENT_AGE_16

        expectChanges()
        check()
    }

    func testModelView_RecomposeScopeCleanup() {
        let washington = Person(PRESIDENT_NAME_1, PRESIDENT_AGE_1)
        let lincoln = Person(PRESIDENT_NAME_16, PRESIDENT_AGE_16)

        let displayLincoln = mutableStateOf(true)

        func Display(_ person: Person) {
            Composable([person]) {
                Text(person.name)
                Text("\(person.age)")
            }
        }

        compose {
            Display(washington)
            if displayLincoln.value {
                Display(lincoln)
            }
        }

        func check() {
            validate { v in
                v.Text(washington.name)
                v.Text("\(washington.age)")
                if displayLincoln.value {
                    v.Text(lincoln.name)
                    v.Text("\(lincoln.age)")
                }
            }
        }
        check()

        displayLincoln.value = false

        expectChanges()
        check()
    }

    private func Display(_ person: Person) {
        Composable([person]) {
            Text(person.name)
            Text("\(person.age)")
            if person.name == PRESIDENT_NAME_16 {
                Text(person.name)
                Text("\(person.age)")
            }
        }
    }

    private func check(_ person: Person, nameOverride: String? = nil) {
        validate { v in
            let name = nameOverride ?? person.name
            v.Text(name)
            v.Text("\(person.age)")
            if name == PRESIDENT_NAME_16 {
                v.Text(name)
                v.Text("\(person.age)")
            }
        }
    }

    // b/122548164
    func testObserverEntering() {
        let president = Person(PRESIDENT_NAME_1, PRESIDENT_AGE_1)

        compose { self.Display(president) }
        check(president)

        president.name = PRESIDENT_NAME_16
        expectChanges()
        check(president)
    }

    func testModelUpdatesNextFrameVisibility() {
        let president = Person(PRESIDENT_NAME_1, PRESIDENT_AGE_1)

        compose { self.Display(president) }
        check(president)

        // schedule commit and recompose by this change, all for next frame
        president.name = PRESIDENT_NAME_16

        // check that changes aren't there yet
        check(president, nameOverride: PRESIDENT_NAME_1)

        expectChanges()
        check(president)
    }
}
