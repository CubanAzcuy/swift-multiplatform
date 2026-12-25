/*
 * Copyright 2018 The Android Open Source Project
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
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// How the indices of `Vertices` make triangles.
public struct VertexMode: Equatable, CustomStringConvertible {
    let value: Int32
    public static let Triangles = VertexMode(value: 0), TriangleStrip = VertexMode(value: 1), TriangleFan = VertexMode(value: 2)
    public static let triangles = Triangles, triangleStrip = TriangleStrip, triangleFan = TriangleFan
    public var description: String {
        switch value { case 0: return "Triangles"; case 1: return "TriangleStrip"; case 2: return "TriangleFan"; default: return "Unknown" }
    }
}
#endif
