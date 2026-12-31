/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: what Linux answers where the shared code asks Android.
#if os(Linux)
// Apps get the same basic types as on Android (ComposeView.jni.android.swift).
@_exported import Glibc
@_exported import Dispatch
@_exported import func SwiftMultiplatformFoundation.CACurrentMediaTime
@_exported import struct SwiftMultiplatformFoundation.CGAffineTransform
@_exported import enum SwiftMultiplatformFoundation.CGPathElementType
@_exported import struct SwiftMultiplatformFoundation.CGPathElement
@_exported import enum SwiftMultiplatformFoundation.CGLineCap
@_exported import enum SwiftMultiplatformFoundation.CGLineJoin
@_exported import enum SwiftMultiplatformFoundation.CGPathFillRule
@_exported import class SwiftMultiplatformFoundation.CGPath
@_exported import class SwiftMultiplatformFoundation.CGMutablePath
@_exported import struct SwiftMultiplatformFoundation.simd_float4x4
@_exported import func SwiftMultiplatformFoundation.simd_reduce_max
@_exported import func SwiftMultiplatformFoundation.simd_abs
@_exported import func SwiftMultiplatformFoundation.simd_min
@_exported import func SwiftMultiplatformFoundation.simd_max
@_exported import enum SwiftMultiplatformFoundation.UIAccessibility
@_exported import struct SwiftMultiplatformFoundation.UIKeyModifierFlags
@_exported import enum SwiftMultiplatformFoundation.UIKeyboardHIDUsage
@_exported import class SwiftMultiplatformFoundation.UIKey
@_exported import func SwiftMultiplatformFoundation.axisRotation
@_exported import func SwiftMultiplatformFoundation.simd_dot
@_exported import func SwiftMultiplatformFoundation.simd_clamp
@_exported import typealias SwiftMultiplatformFoundation.CGFloat
@_exported import struct SwiftMultiplatformFoundation.CGPoint
@_exported import struct SwiftMultiplatformFoundation.CGSize
@_exported import struct SwiftMultiplatformFoundation.CGVector
@_exported import struct SwiftMultiplatformFoundation.CGRect
@_exported import enum SwiftMultiplatformFoundation.UIReturnKeyType
@_exported import enum SwiftMultiplatformFoundation.UIKeyboardType
@_exported import enum SwiftMultiplatformFoundation.UITextAutocapitalizationType
@_exported import struct SwiftMultiplatformFoundation.UITextContentType
/// Skia has everything the newest Android level asked about (blur, shaders).
package func android_get_device_api_level() -> Int32 { 36 }
#endif
