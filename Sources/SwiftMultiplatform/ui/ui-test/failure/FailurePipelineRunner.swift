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
// Modified for SwiftMultiplatform: translated to Swift; the files go to the temporary directory and, under XCTest, are attached to the test.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif
import SwiftMultiplatformRuntime

/// Screenshot and hierarchy of a test that failed, then the handlers of its `TestFailurePolicy`.
final class FailurePipelineRunner {
    private let config: ComposeUiTestConfig
    private var hasRun = false
    init(_ config: ComposeUiTestConfig) { self.config = config }

    func runPipeline(_ error: Error, _ test: ComposeUiTest) {
        guard !hasRun else { return }
        hasRun = true
        let policy = config.failurePolicy
        let screenshot = policy.screenshotCaptureMode.resolve("MC_TEST_SCREENSHOT_ON_FAILURE")
        let hierarchy = policy.uiHierarchyCaptureMode.resolve("MC_TEST_HIERARCHY_ON_FAILURE")
        #if os(Android) || os(Linux)
        // No files here: the hierarchy goes to logcat, and there is no picture without a view on screen.
        let artifacts: [FailureArtifact] = []
        if hierarchy { logTest("ComposeUiTest", (try? test.runWithoutImplicitWait { try test.onAllNodes(.isRoot()).printToString(maxDepth: .max) })
            ?? "No UI hierarchy found") }
        _ = screenshot
        #else
        var artifacts: [FailureArtifact] = []
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("compose-ui-test")
        let stamp = DispatchTime.now().uptimeNanoseconds
        func export(_ type: FailureArtifact.ArtifactType, _ fileName: String, _ write: (URL) throws -> Void) {
            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                let url = directory.appendingPathComponent(fileName)
                try write(url)
                artifacts.append(FailureArtifact(type: type, fileName: fileName, url: url))
            } catch let e {
                NSLog("ComposeUiTest: failed to capture %@: %@", fileName, "\(e)")
            }
        }
        if screenshot { export(.screenshot, "\(stamp)_screenshot.png") { try ScreenshotHandler.export(test, to: $0) } }
        if hierarchy { export(.uiHierarchy, "\(stamp)_ui.txt") { try UiHierarchyHandler.export(test, to: $0) } }
        attachToXCTest(artifacts)
        #endif
        let context = FailureContext(error: error, artifacts: artifacts)
        for handler in policy.failureHandlers {
            do { try handler.onTestFailed(context) }
            catch let e {
                #if os(Android) || os(Linux)
                logTest("ComposeUiTest", "failure handler \(type(of: handler)) threw: \(e)")
                #else
                NSLog("ComposeUiTest: failure handler %@ threw: %@", "\(type(of: handler))", "\(e)")
                #endif
            }
        }
    }

    #if canImport(UIKit)
    /// The library cannot link XCTest (apps link it too), so its classes are asked for at run time.
    private func attachToXCTest(_ artifacts: [FailureArtifact]) {
        guard !artifacts.isEmpty, let context = NSClassFromString("XCTContext") as? NSObject.Type,
              let attachment = NSClassFromString("XCTAttachment") as? NSObject.Type else { return }
        let run = NSSelectorFromString("runActivityNamed:block:")
        let make = NSSelectorFromString("attachmentWithContentsOfFileAtURL:")
        let add = NSSelectorFromString("addAttachment:")
        guard context.responds(to: run), attachment.responds(to: make) else { return }
        let block: @convention(block) (NSObject) -> Void = { activity in
            for a in artifacts {
                guard activity.responds(to: add), let made = attachment.perform(make, with: a.url as NSURL)?.takeUnretainedValue() else { continue }
                _ = activity.perform(add, with: made)
            }
        }
        _ = context.perform(run, with: "Compose failure artifacts" as NSString, with: block)
    }
    #endif
}
#endif
