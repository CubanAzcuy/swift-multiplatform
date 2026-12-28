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
// Modified for SwiftMultiplatform: translated to Swift (with ComposeUiTestConfig.android.kt). There are no effectContext and runTestContext: effects are Swift tasks, which take no context.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif
import SwiftMultiplatformRuntime

/// Compose's ComposeUiTestConfig.
public struct ComposeUiTestConfig {
    /// How long, in real seconds, the test waits for the content and its idling resources before it gives up.
    public var testTimeout: TimeInterval
    /// The input mode the content starts in.
    public var inputMode: InputMode
    public var failurePolicy: TestFailurePolicy
    /// How far a size or position may be from the expected one in the bounds assertions, in points. nil: half a point.
    public var boundsAssertionTolerance: CGFloat?

    public init(testTimeout: TimeInterval = 60, inputMode: InputMode? = nil, failurePolicy: TestFailurePolicy = TestFailurePolicy(),
                boundsAssertionTolerance: CGFloat? = nil) {
        #if os(tvOS)
        let platformMode = InputMode.keyboard           // the remote moves the focus
        #else
        let platformMode = InputMode.touch
        #endif
        self.testTimeout = testTimeout
        self.inputMode = inputMode ?? platformMode
        self.failurePolicy = failurePolicy
        self.boundsAssertionTolerance = boundsAssertionTolerance
    }
}

/// What is kept of a test that fails.
public struct TestFailurePolicy {
    public struct CaptureMode: Equatable, CustomStringConvertible {
        private let value: Int
        private init(_ value: Int) { self.value = value }
        public static let Unspecified = CaptureMode(0), Enabled = CaptureMode(1), Disabled = CaptureMode(2)
        public static let unspecified = Unspecified, enabled = Enabled, disabled = Disabled
        public var description: String {
            switch value { case 1: return "CaptureMode.Enabled"; case 2: return "CaptureMode.Disabled"; default: return "CaptureMode.Unspecified" }
        }
        /// Unspecified: what the environment variable says ("true" or "1"), else off.
        func resolve(_ variable: String) -> Bool {
            if self == .Enabled { return true }
            if self == .Disabled { return false }
            #if os(Android) || os(Linux)
            let v = getenv(variable).map { String(cString: $0) }
            #else
            let v = ProcessInfo.processInfo.environment[variable]
            #endif
            return v == "true" || v == "1"
        }
    }
    public var screenshotCaptureMode: CaptureMode
    public var uiHierarchyCaptureMode: CaptureMode
    public var failureHandlers: [any TestFailureHandler]

    public init(screenshotCaptureMode: CaptureMode = .Unspecified, uiHierarchyCaptureMode: CaptureMode = .Unspecified,
                failureHandlers: [any TestFailureHandler] = []) {
        self.screenshotCaptureMode = screenshotCaptureMode
        self.uiHierarchyCaptureMode = uiHierarchyCaptureMode
        self.failureHandlers = failureHandlers
    }
}

public struct FailureArtifact {
    public enum ArtifactType: CustomStringConvertible {
        case screenshot, uiHierarchy
        public static let Screenshot = ArtifactType.screenshot, UiHierarchy = ArtifactType.uiHierarchy
        public var description: String { self == .screenshot ? "Type.Screenshot" : "Type.UiHierarchy" }
    }
    public let type: ArtifactType
    public let fileName: String
    /// Where the file was written.
    public let url: URL
}

public struct FailureContext {
    public let error: Error
    public let artifacts: [FailureArtifact]
}

public protocol TestFailureHandler {
    func onTestFailed(_ context: FailureContext) throws
}
#endif
