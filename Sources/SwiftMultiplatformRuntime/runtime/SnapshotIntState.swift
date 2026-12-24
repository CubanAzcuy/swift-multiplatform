/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; Swift's generics don't box, so these are names on MutableState<Int>.

/// A state holding a Int, read only.
public typealias IntState = any ComposeState<Int>
/// A state holding a Int.
public typealias MutableIntState = MutableState<Int>

public func mutableIntStateOf(_ value: Int) -> MutableIntState { mutableStateOf(value) }

public extension ComposeState where Value == Int {
    var intValue: Int { value }
}
public extension MutableState where T == Int {
    var intValue: Int {
        get { value }
        set { value = newValue }
    }
}
