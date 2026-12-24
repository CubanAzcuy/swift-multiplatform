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
// Modified for SwiftMultiplatform: translated to Swift. Equality and descriptions are left out.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

final class ContextMenuState {
    enum Status: Equatable {
        /// Open at `offset`, in the area's coordinates.
        case open(offset: CGPoint)
        case closed
    }
    private let held: MutableState<Status>
    var status: Status { get { held.value } set { held.value = newValue } }
    init(_ initialStatus: Status = .closed) { held = mutableStateOf(initialStatus) }
    func close() { status = .closed }
}
#endif
