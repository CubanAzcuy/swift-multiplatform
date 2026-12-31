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
// Modified for SwiftMultiplatform: translated to Swift. On iOS the back swipe and LocalDismiss go through BackHandler; there is no gesture progress to follow there.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

/// Back goes through the navigator's history; on Android and Linux the gesture previews it.
public func ThreePaneScaffoldPredictiveBackHandler<T: Hashable>(navigator: ThreePaneScaffoldNavigator<T>, backBehavior: BackNavigationBehavior,
                                                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    let enabled = navigator.canNavigateBack(backBehavior)
#if os(Android) || os(Linux)
    PredictiveBackHandler(enabled: enabled, file: file, line: line, column: column) { progress in
        for await backEvent in progress {
            await navigator.seekBack(backBehavior, fraction: backProgressToStateProgress(backEvent.progress, navigator.scaffoldValue))
        }
        if Task.isCancelled {
            _ = scope.launch { await navigator.seekBack(backBehavior, fraction: 0) }        // the finger let go
        } else {
            _ = scope.launch { await navigator.navigateBack(backBehavior) }
        }
    }
#else
    BackHandler(enabled: enabled, file: file, line: line, column: column) {
        _ = scope.launch { await navigator.navigateBack(backBehavior) }
    }
#endif
}

func backProgressToStateProgress(_ progress: Float, _ scaffoldValue: ThreePaneScaffoldValue) -> Float {
    let ratio: Float
    switch scaffoldValue.expandedCount {
    case 1: ratio = 0.1
    case 2: ratio = 0.15
    default: ratio = 0.2
    }
    return CubicBezierEasing(0.1, 0.1, 0, 1).transform(progress) * ratio
}
#endif
