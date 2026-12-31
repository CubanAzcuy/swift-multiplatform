/*
 * Copyright 2019 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's SpringEstimationTest.kt.
import Foundation
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

private let TwoFrames60fpsMillis: Int64 = 33

/// Google's is parameterized over mass and stiffness, with one `runTestCases` for each pair; here one test runs them all. Its
/// SpringSimulation.updateValues is SpringSolution.state at the same whole milliseconds.
final class SpringEstimationTest: XCTestCase {
    private struct TestCase {
        let mass, springConstant, dampingCoefficient, initialVelocity, initialDisplacement: Double
        var dampingRatio: Double { dampingCoefficient / (2.0 * (springConstant * mass).squareRoot()) }
        var stiffness: Double { springConstant / mass }
    }

    func testRunTestCases() {
        var parameters: [(m: Double, k: Double)] = []
        for m in stride(from: 1, through: 100, by: 2) {
            for k in stride(from: 1, through: 1000, by: 20) { parameters.append((Double(m * m), Double(k * k))) }
        }
        parameters.append((10_000, 1))      // Additional edge cases to test for

        let lock = NSLock()
        var failed: [String] = []
        var failures = 0
        DispatchQueue.concurrentPerform(iterations: parameters.count) { i in
            let (m, k) = parameters[i]
            for testCase in generateTestCases(m, k) {
                if let reason = runTestCase(testCase) {
                    lock.lock()
                    failures += 1
                    if failed.count < 20 { failed.append("\(testCase) \(reason)") }
                    lock.unlock()
                }
            }
        }
        XCTAssertEqual(failures, 0, failed.joined(separator: "\n"))
    }

    /// nil: passed.
    private func runTestCase(_ testCase: TestCase) -> String? {
        let springSimulation = SpringSolution(stiffness: Float(testCase.stiffness), dampingRatio: Float(testCase.dampingRatio))
        let endTime = estimateAnimationDurationMillis(springConstant: testCase.springConstant,
                                                      dampingCoefficient: testCase.dampingCoefficient, mass: testCase.mass,
                                                      initialVelocity: testCase.initialVelocity,
                                                      initialDisplacement: testCase.initialDisplacement, delta: 1.0)
        let alternateEndTime = estimateAnimationDurationMillis(stiffness: testCase.stiffness, dampingRatio: testCase.dampingRatio,
                                                               initialVelocity: testCase.initialVelocity,
                                                               initialDisplacement: testCase.initialDisplacement, delta: 1.0)
        // Test that the alternate implementation gives the same answer within 1ms.
        if abs(endTime - alternateEndTime) > 1 { return "stiffness/dampingRatio implementation discrepancy" }
        if endTime == Int64.max { return "End time +infinity" }

        func value(_ timeElapsed: Int64) -> Float {
            abs(Float(springSimulation.state(x0: Double(Float(testCase.initialDisplacement)), v0: Double(Float(testCase.initialVelocity)),
                                             t: Double(timeElapsed) / 1000).x))
        }
        let after = value(endTime + TwoFrames60fpsMillis)
        let before = value(max(endTime - TwoFrames60fpsMillis, 0))
        let at = value(endTime)
        let pass: Bool
        if testCase.dampingRatio >= 1.0 {
            // Two frames before the settling time x(t) is beyond the threshold, two frames after within it; or, close to
            // the inflection point, both are below the threshold.
            pass = (before >= 0.999 && after <= 1.001) || (at >= 0.999 && before < at && after < at)
        } else {
            // Under-damped x(t) oscillates, so the conditions above may fail erroneously.
            pass = after < 1.00
        }
        return pass ? nil : "before \(before) at \(at) after \(after), end \(endTime)"
    }

    private func generateTestCases(_ m: Double, _ k: Double) -> [TestCase] {
        var testCases: [TestCase] = []
        testCases.reserveCapacity(28_000)
        // General test cases that broadly cover the over and under damped ones
        for c in stride(from: 1, through: 10_000, by: 500) {
            for v0 in stride(from: -200_000, through: 200_000, by: 100_000) {
                for p0 in stride(from: -10_000, through: 10_000, by: 100) where !(v0 == 0 && p0 == 0) {
                    testCases.append(TestCase(mass: m, springConstant: k, dampingCoefficient: Double(c), initialVelocity: Double(v0),
                                              initialDisplacement: Double(p0)))
                }
            }
        }
        // Critically damped: c^2 = 4mk
        let c = 2.0 * (k * m).squareRoot()
        for v0 in stride(from: -200_000, through: 200_000, by: 10_000) {
            for p0 in stride(from: -10_000, through: 10_000, by: 100) where !(v0 == 0 && p0 == 0) {
                testCases.append(TestCase(mass: m, springConstant: k, dampingCoefficient: c, initialVelocity: Double(v0),
                                          initialDisplacement: Double(p0)))
            }
        }
        return testCases
    }
}
