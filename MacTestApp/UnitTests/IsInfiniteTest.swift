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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's IsInfiniteTest.kt.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class IsInfiniteTest: XCTestCase {
    private func check(_ spec: AnimationSpec, infinite: Bool, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(spec.vectorize(TwoWayConverter<Float>.float).isInfinite, infinite, file: file, line: line)
        let animation = TargetBasedAnimation(animationSpec: spec, typeConverter: .float, initialValue: 0, targetValue: 0)
        XCTAssertEqual(animation.isInfinite, infinite, file: file, line: line)
    }

    func testTweenIsFinite() { check(tween(), infinite: false) }

    func testSnapIsFinite() { check(snap(), infinite: false) }

    func testKeyFramesIsFinite() { check(keyframes { $0.durationMillis = 100 }, infinite: false) }

    func testSpringIsFinite() { check(spring(), infinite: false) }

    func testFiniteRepeatableIsFinite() { check(.repeatable(10, tween()), infinite: false) }

    func testInfiniteRepeatableIsInfinite() { check(.infiniteRepeatable(tween()), infinite: true) }

    func testExponentialDecayAnimationIsFinite() {
        let decaySpec = exponentialDecay()
        XCTAssertFalse(DecayAnimation(animationSpec: decaySpec, typeConverter: .float, initialValue: Float(0), initialVelocity: 0).isInfinite)
    }

    func testDecayAnimationIsFinite() {
        let decaySpec = FloatExponentialDecaySpec()
        XCTAssertFalse(DecayAnimation(animationSpec: decaySpec.generateDecayAnimationSpec(), typeConverter: .float,
                                      initialValue: Float(0), initialVelocity: 0).isInfinite)
    }
}
