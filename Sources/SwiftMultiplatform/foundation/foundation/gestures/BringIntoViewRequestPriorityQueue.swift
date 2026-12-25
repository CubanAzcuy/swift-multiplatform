/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. A request is resumed with false where Kotlin cancels its continuation.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The requests a scroll container brings into view. Each contains the ones after it: the last is the smallest.
@MainActor
final class BringIntoViewRequestPriorityQueue {
    final class Request {
        let currentBounds: () -> CGRect?
        /// True when it is in view (or nothing is left to show), false when it is given up.
        private var continuation: ((Bool) -> Void)?
        init(_ currentBounds: @escaping () -> CGRect?, _ continuation: @escaping (Bool) -> Void) {
            self.currentBounds = currentBounds; self.continuation = continuation
        }
        func resume(_ done: Bool = true) { let c = continuation; continuation = nil; c?(done) }
    }
    private var requests: [Request] = []
    var size: Int { requests.count }
    var isEmpty: Bool { requests.isEmpty }

    /// False when there is nothing to show: the request is done with.
    func enqueue(_ request: Request) -> Bool {
        guard let bounds = request.currentBounds() else { request.resume(); return false }
        var i = requests.count - 1
        while i >= 0 {
            if i < requests.count, let r = requests[i].currentBounds() {
                if Self.contains(r, bounds) {
                    requests.insert(request, at: i + 1)
                    return true
                } else if !Self.contains(bounds, r), i >= requests.count - 1 {      // Kotlin's `for (j in size - 1..i)`
                    remove(requests[i])?.resume(false)
                }
            }
            i -= 1
        }
        requests.insert(request, at: 0)
        return true
    }
    private static func contains(_ a: CGRect, _ b: CGRect) -> Bool {
        b.minX >= a.minX && b.minY >= a.minY && b.maxX <= a.maxX && b.maxY <= a.maxY
    }
    @discardableResult
    func remove(_ request: Request) -> Request? {
        guard let i = requests.firstIndex(where: { $0 === request }) else { return nil }
        return requests.remove(at: i)
    }
    func forEachFromSmallest(_ block: (CGRect?) -> Bool) {
        for r in requests.reversed() where !block(r.currentBounds()) { return }
    }
    func resumeAndRemoveAll() {
        let all = requests
        requests = []
        all.forEach { $0.resume() }
    }
    func resumeAndRemoveWhile(_ block: (CGRect?) -> Bool) {
        while let last = requests.last, block(last.currentBounds()) { requests.removeLast().resume() }
    }
    func cancelAndRemoveAll() {
        let all = requests
        requests = []
        all.forEach { $0.resume(false) }
    }
}
#endif
