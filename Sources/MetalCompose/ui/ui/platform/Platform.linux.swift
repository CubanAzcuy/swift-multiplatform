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
// Modified for MetalCompose: what Linux answers where the shared code asks Android.
#if os(Linux)
// Apps get the same basic types as on Android (ComposeView.jni.android.swift).
@_exported import Glibc
@_exported import Dispatch
@_exported import func ComposeFoundation.CACurrentMediaTime
@_exported import struct ComposeFoundation.CGAffineTransform
@_exported import enum ComposeFoundation.CGPathElementType
@_exported import struct ComposeFoundation.CGPathElement
@_exported import enum ComposeFoundation.CGLineCap
@_exported import enum ComposeFoundation.CGLineJoin
@_exported import enum ComposeFoundation.CGPathFillRule
@_exported import class ComposeFoundation.CGPath
@_exported import class ComposeFoundation.CGMutablePath
@_exported import struct ComposeFoundation.simd_float4x4
@_exported import func ComposeFoundation.simd_reduce_max
@_exported import func ComposeFoundation.simd_abs
@_exported import func ComposeFoundation.simd_min
@_exported import func ComposeFoundation.simd_max
@_exported import enum ComposeFoundation.UIAccessibility
@_exported import struct ComposeFoundation.UIKeyModifierFlags
@_exported import enum ComposeFoundation.UIKeyboardHIDUsage
@_exported import class ComposeFoundation.UIKey
@_exported import func ComposeFoundation.axisRotation
@_exported import func ComposeFoundation.simd_dot
@_exported import func ComposeFoundation.simd_clamp
@_exported import typealias ComposeFoundation.CGFloat
@_exported import struct ComposeFoundation.CGPoint
@_exported import struct ComposeFoundation.CGSize
@_exported import struct ComposeFoundation.CGVector
@_exported import struct ComposeFoundation.CGRect
@_exported import enum ComposeFoundation.UIReturnKeyType
@_exported import enum ComposeFoundation.UIKeyboardType
@_exported import enum ComposeFoundation.UITextAutocapitalizationType
@_exported import struct ComposeFoundation.UITextContentType
/// Skia has everything the newest Android level asked about (blur, shaders).
func android_get_device_api_level() -> Int32 { 36 }
#endif
