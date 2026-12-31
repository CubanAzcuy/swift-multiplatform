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
// Modified for SwiftMultiplatform: translated to Swift. Only the pickers' icons.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// The icons only the pickers use, from the original's internal/Icons.kt.
enum PickerIcons {
    static let edit = icon("Filled.Edit", "M3 17.25V21h3.75L17.81 9.94l-3.75-3.75L3 17.25zM20.71 7.04c0.39-0.39 0.39-1.02 0-1.41l-2.34-2.34c-0.39-0.39-1.02-0.39-1.41 0l-1.83 1.83l3.75 3.75l1.83-1.83z")
    static let dateRange = icon("Filled.DateRange", "M9 11L7 11v2h2v-2zM13 11h-2v2h2v-2zM17 11h-2v2h2v-2zM19 4h-1L18 2h-2v2L8 4L8 2L6 2v2L5 4c-1.11 0-1.99 0.9-1.99 2L3 20c0 1.1 0.89 2 2 2h14c1.1 0 2-0.9 2-2L21 6c0-1.1-0.9-2-2-2zM19 20L5 20L5 9h14v11z")
    static let arrowDropDown = icon("Filled.ArrowDropDown", "M7 10l5 5l5-5z")
    static let keyboardArrowLeft = icon("AutoMirrored.Filled.KeyboardArrowLeft", "M15.41 16.59L10.83 12l4.58-4.59L14 6l-6 6l6 6l1.41-1.41z", autoMirror: true)
    static let keyboardArrowRight = icon("AutoMirrored.Filled.KeyboardArrowRight", "M8.59 16.59L13.17 12L8.59 7.41L10 6l6 6l-6 6l-1.41-1.41z", autoMirror: true)
    static let keyboard = icon("Filled.Keyboard", "M4 19Q3.18 19 2.59 18.41T2 17V7Q2 6.18 2.59 5.59T4 5H20q0.83 0 1.41 0.59Q22 6.18 22 7V17q0 0.82-0.59 1.41T20 19H4zM8 16h8V14H8v2zM5 13H7V11H5v2zm3 0h2V11H8v2zm3 0h2V11H11v2zm3 0h2V11H14v2zm3 0h2V11H17v2zM5 10H7V8H5v2zm3 0h2V8H8v2zm3 0h2V8H11v2zm3 0h2V8H14v2zm3 0h2V8H17v2z")
    static let schedule = icon("Filled.Schedule", "M15.3 16.7l1.4-1.4L13 11.6V7H11v5.4l4.3 4.3zM12 22Q9.93 22 8.1 21.21Q6.28 20.43 4.93 19.08Q3.58 17.73 2.79 15.9T2 12Q2 9.92 2.79 8.1Q3.58 6.27 4.93 4.93Q6.28 3.57 8.1 2.79Q9.93 2 12 2t3.9 0.79t3.17 2.14q1.35 1.35 2.14 3.17Q22 9.92 22 12t-0.79 3.9t-2.14 3.17q-1.35 1.35-3.17 2.14T12 22z")
    static let swipeVertical = icon("Filled.SwipeVertical", "M16.45 20.83q-0.57 0.2-1.16 0.19T14.15 20.73L7.6 17.68l0.45-1q0.25-0.5 0.7-0.81t1-0.36l1.7-0.13L8.65 7.7Q8.5 7.3 8.68 6.94T9.25 6.43q0.4-0.15 0.76 0.02t0.51 0.57l2.4 6.58l0.95-0.35L12.95 10.68Q12.8 10.27 12.93 9.79T13.45 9.15t0.76 0.03t0.51 0.58l1.02 2.82l0.93-0.35L16 10.35Q15.85 9.95 16.03 9.59Q16.2 9.23 16.6 9.07T17.36 9.1q0.36 0.17 0.51 0.57l0.68 1.88L19.5 11.2q-0.15-0.4 0.03-0.76Q19.7 10.07 20.1 9.92t0.76 0.03t0.51 0.57l1.38 3.75q0.58 1.58-0.11 3.06q-0.69 1.49-2.26 2.06l-3.93 1.43zM2 22V20.5H4.03Q2.55 18.7 1.78 16.52T1 12T1.78 7.47T4.03 3.5H2V2H7V7H5.5V4.1Q4.05 5.75 3.28 7.77T2.5 12t0.78 4.23T5.5 19.9V17H7v5H2z")

    private static func icon(_ name: String, _ data: String, autoMirror: Bool = false) -> ImageVector {
        ImageVector.Builder(name: name, defaultWidth: 24, defaultHeight: 24, viewportWidth: 24, viewportHeight: 24, autoMirror: autoMirror).addPath(addPathNodes(data), fill: SolidColor(.black)).build()
    }
}
#endif
