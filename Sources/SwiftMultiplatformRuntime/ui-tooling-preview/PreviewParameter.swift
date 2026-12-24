/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Swift has no annotations on parameters, so `@PreviewParameter` is the `parameter:` and
// `limit:` of `@Preview` and the other preview macros.

/// Implemented by any provider of values that you want passed to a preview function, one preview each.
///
///     struct UserProvider: PreviewParameterProvider {
///         var values: [User] { [User("Ada"), User("Alan")] }
///     }
///     @Preview(parameter: UserProvider.self) @Composable func ProfilePreview(user: User) { Profile(user) }
public protocol PreviewParameterProvider {
    associatedtype Values: Sequence
    init()
    /// The values to pass to the preview function. An endless sequence needs a `limit`.
    var values: Values { get }
    /// The number of elements in `values`.
    var count: Int { get }
    /// A name for the value at `index` of `values`, shown by the tools. Nil or empty: the default.
    func getDisplayName(_ index: Int) -> String?
}

public extension PreviewParameterProvider {
    var count: Int { values.reduce(0) { n, _ in n + 1 } }
    func getDisplayName(_ index: Int) -> String? { nil }
}
