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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif

public struct ThreePaneScaffoldAdaptStrategies: Equatable {
    private let primaryPaneAdaptStrategy, secondaryPaneAdaptStrategy, tertiaryPaneAdaptStrategy: AdaptStrategy
    public init(primaryPaneAdaptStrategy: AdaptStrategy, secondaryPaneAdaptStrategy: AdaptStrategy, tertiaryPaneAdaptStrategy: AdaptStrategy) {
        self.primaryPaneAdaptStrategy = primaryPaneAdaptStrategy
        self.secondaryPaneAdaptStrategy = secondaryPaneAdaptStrategy
        self.tertiaryPaneAdaptStrategy = tertiaryPaneAdaptStrategy
    }
    public subscript(role: ThreePaneScaffoldRole) -> AdaptStrategy {
        switch role {
        case .primary: return primaryPaneAdaptStrategy
        case .secondary: return secondaryPaneAdaptStrategy
        case .tertiary: return tertiaryPaneAdaptStrategy
        }
    }
}
#endif
