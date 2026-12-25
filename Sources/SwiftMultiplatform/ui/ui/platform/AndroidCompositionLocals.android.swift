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
// Modified for SwiftMultiplatform: what Android has of its own, as JavaObjects.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

#if os(Android)
/// The context of the view the content is in, for making views and asking Android things. Outside a `ComposeView`, the activity.
public let LocalContext = staticCompositionLocalOf { javaActivity() }

/// The context's `android.content.res.Resources`; a change of the configuration is heard of.
public let LocalResources = compositionLocalWithComputedDefaultOf { scope -> JavaObject in
    _ = scope.currentValue(LocalConfiguration)
    return scope.currentValue(LocalContext).call("getResources").object!
}

/// The view tree's `androidx.savedstate.SavedStateRegistryOwner`; nil outside a `ComposeView` or where there is none.
public let LocalSavedStateRegistryOwner = staticCompositionLocalOf { nil as JavaObject? }

/// The activity's `android.view.Window`; nil outside an activity.
public let LocalWindow = staticCompositionLocalOf { nil as JavaObject? }

extension ComposeView {
    /// What Kotlin answers about this view.
    func javaObject(_ question: String) -> JavaObject? { JavaObject.call("dev.swiftmultiplatform.Bridge", question, .int(number)).object }
}
#endif

/// ProvideAndroidCompositionLocals: what only Android has. Linux has none of it.
func ProvideAndroidCompositionLocals(_ view: ComposeView, content: () -> Void) {
    #if os(Android)
    SaveableStateHolder.aroundPage = saveablePageOwner
    CompositionLocalProvider(LocalContext.provides(view.javaContext ?? javaActivity()),
                             LocalSavedStateRegistryOwner.provides(view.javaSavedStateOwner),
                             LocalWindow.provides(view.javaWindow), content: content)
    #else
    content()
    #endif
}
#endif
