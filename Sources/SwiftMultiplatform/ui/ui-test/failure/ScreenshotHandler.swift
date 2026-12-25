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
// Modified for SwiftMultiplatform: translated to Swift; the picture is the ComposeView's, drawn through Metal.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime

enum ScreenshotHandler {
    static func export(_ test: ComposeUiTest, to url: URL) throws {
        guard let view = test.view, let image = view.captureImage(rect: nil),
              let png = UIImage(cgImage: image, scale: view.contentScaleFactor, orientation: .up).pngData() else {
            throw ComposeTestAssertionError("There is nothing to take a picture of")
        }
        try png.write(to: url)
    }
}
#endif
