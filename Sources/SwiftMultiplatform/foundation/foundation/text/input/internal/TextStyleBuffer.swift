/*
 * Copyright 2025 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. The original keeps the ranges in a gap buffer and an interval tree
// (IntIntervalTree, Interval) for speed with very many of them; here they are a list, with the same rules.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The styles on a text and how they move when it is edited.
final class TextStyleBuffer {
    struct Entry: Equatable {
        let id: Int
        var item: AnyHashable
        var start: Int, end: Int
        var startExpands: Bool, endExpands: Bool
    }
    private(set) var all: [Entry] = []
    private var nextId = 0
    init() {}
    func copy() -> TextStyleBuffer { let c = TextStyleBuffer(); c.all = all; c.nextId = nextId; return c }
    var isEmpty: Bool { all.isEmpty }

    /// TextStyleBuffer.Saver: [start, end, startExpands, endExpands, the style as a saved AnnotatedString] for each.
    var saved: [Any] {
        all.map { e in
            let span = (e.item.base as? SpanStyle).map { [AnnotatedString.Range($0, start: 0, end: 0)] } ?? []
            let paragraph = (e.item.base as? ParagraphStyle).map { [AnnotatedString.Range($0, start: 0, end: 0)] } ?? []
            let carrier = AnnotatedString("", spanStyles: span, paragraphStyles: paragraph)
            return [e.start, e.end, e.startExpands, e.endExpands, saveAnnotatedString(carrier)] as [Any]
        }
    }
    convenience init(saved: [Any]) {
        self.init()
        for entry in saved {
            guard let a = entry as? [Any], a.count == 5, let start = a[0] as? Int, let end = a[1] as? Int,
                  let startExpands = a[2] as? Bool, let endExpands = a[3] as? Bool, let carrier = restoreAnnotatedString(a[4]),
                  let item = carrier.spanStyles.first.map({ AnyHashable($0.item) }) ?? carrier.paragraphStyles.first.map({ AnyHashable($0.item) })
            else { continue }
            nextId += 1
            all.append(Entry(id: nextId, item: item, start: start, end: end, startExpands: startExpands, endExpands: endExpands))
        }
    }

    @discardableResult
    func add(_ item: AnyHashable, _ start: Int, _ end: Int, _ policy: ExpandPolicy) -> Int {
        nextId += 1
        all.append(Entry(id: nextId, item: item, start: start, end: end, startExpands: policy.startExpands, endExpands: policy.endExpands))
        return nextId
    }
    func remove(_ id: Int) -> Bool {
        guard let i = all.firstIndex(where: { $0.id == id }) else { return false }
        all.remove(at: i)
        return true
    }
    func entry(_ id: Int) -> Entry? { all.first { $0.id == id } }
    func change(_ id: Int, _ f: (inout Entry) -> Void) { if let i = all.firstIndex(where: { $0.id == id }) { f(&all[i]) } }
    func clear() { all.removeAll() }

    /// Those that meet `start..<end`, in the order they were added.
    func entries(_ start: Int, _ end: Int) -> [Entry] {
        start > end ? [] : all.filter { e in
            (start == end || e.start == e.end) && start == e.start || start < e.end && e.start < end
        }
    }

    /// `start..<end` became `length` characters: the old ones go first, then the new ones come in at `start`.
    func replaceText(_ start: Int, _ end: Int, _ length: Int) {
        let deleted = end - start
        all = all.compactMap { entry in
            var e = entry
            // An edge in the deleted text is now at `start`; its policy says on which side of the new text.
            let touched = e.start >= start && e.start <= end || e.end >= start && e.end <= end
            func kept(_ p: Int) -> Int { p < start ? p : p <= end ? start : p - deleted }
            var a = kept(e.start), b = kept(e.end)
            if deleted > 0, touched, a >= b { return nil }
            if a > start || a == start && !e.startExpands { a += length }
            if b > start || b == start && e.endExpands { b += length }
            e.start = a; e.end = max(a, b)
            return e
        }
    }
}
#endif
