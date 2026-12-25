/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; the class is in Snapshot.swift, here are the rest of MutableList, `subList` and the list iterator.

public extension SnapshotStateList {
    /// A view of the elements in `fromIndex..<toIndex`: what is changed in it is changed in the list. The list must not be changed
    /// otherwise while the view is used.
    func subList(_ fromIndex: Int, _ toIndex: Int) -> SnapshotStateSubList<Element> {
        precondition(fromIndex >= 0 && fromIndex <= toIndex && toIndex <= count, "fromIndex or toIndex are out of bounds")
        return SnapshotStateSubList(self, fromIndex, toIndex)
    }
    /// Walks the list both ways and can change it on the way (Kotlin's `listIterator`).
    func listIterator(_ index: Int = 0) -> SnapshotStateListIterator<Element> {
        precondition(index >= 0 && index <= count, "index is out of bounds")
        return SnapshotStateListIterator(self, index)
    }
    func add(_ element: Element) { append(element) }
    func add(_ index: Int, _ element: Element) { insert(element, at: index) }
    func addAll<S: Sequence>(at index: Int, _ elements: S) where S.Element == Element {
        let new = Array(elements)
        if !new.isEmpty { mutate { $0.insert(contentsOf: new, at: index) } }
    }
    func removeRange(_ fromIndex: Int, _ toIndex: Int) { removeSubrange(fromIndex..<toIndex) }
    func clear() { if !current.isEmpty { removeAll() } }

    /// What changes when the list does, whoever changed it.
    internal var modification: Int { SnapshotEngine.withLock { SnapshotEngine.read(self, as: [Element].self).structure } }
}

public extension SnapshotStateList where Element: Equatable {
    func containsAll<S: Sequence>(_ elements: S) -> Bool where S.Element == Element {
        let all = values
        return elements.allSatisfy { all.contains($0) }
    }
    /// Removes the first element equal to `element`.
    @discardableResult func remove(_ element: Element) -> Bool {
        var removed = false
        update { list in   // found and removed in one write, unobserved: removing is no read
            var new = list
            removed = false
            if let i = new.firstIndex(of: element) { new.remove(at: i); removed = true }
            return new
        }
        return removed
    }
    /// Removes every element that is in `elements`.
    @discardableResult func removeAll<S: Sequence>(_ elements: S) -> Bool where S.Element == Element {
        let gone = Array(elements), before = current
        guard before.contains(where: { gone.contains($0) }) else { return false }
        removeAll { gone.contains($0) }
        return true
    }
}

public extension SnapshotStateList where Element: Comparable {
    /// In one write, not one for each swap.
    func sort() { sort(by: <) }
}

/// `subList` of a `SnapshotStateList`.
public final class SnapshotStateSubList<Element>: RandomAccessCollection, MutableCollection {
    private let list: SnapshotStateList<Element>
    private let offset: Int
    private var size: Int
    private var modification: Int

    init(_ list: SnapshotStateList<Element>, _ fromIndex: Int, _ toIndex: Int) {
        self.list = list
        offset = fromIndex
        size = toIndex - fromIndex
        modification = list.modification
    }

    private func validate() { precondition(list.modification == modification, "ConcurrentModificationException") }
    private func changed(_ change: () -> Void) {
        validate()
        change()
        modification = list.modification
    }

    public var startIndex: Int { 0 }
    public var endIndex: Int { validate(); return size }
    public subscript(position: Int) -> Element {
        get { validate(); precondition(position >= 0 && position < size, "index is out of bounds"); return list[offset + position] }
        set { precondition(position >= 0 && position < size, "index is out of bounds"); changed { list[offset + position] = newValue } }
    }
    /// Walks the view both ways; it cannot change the list (as in Compose, where the view's iterator throws).
    public func listIterator(_ index: Int = 0) -> SnapshotStateSubListIterator<Element> {
        validate()
        precondition(index >= 0 && index <= size, "index is out of bounds")
        return SnapshotStateSubListIterator(self, index)
    }
    public func addAll<S: Sequence>(at index: Int, _ elements: S) where S.Element == Element {
        precondition(index >= 0 && index <= size, "index is out of bounds")
        let new = Array(elements)
        changed { list.addAll(at: offset + index, new); size += new.count }
    }
    /// Takes out every element that `shouldRemove` says, in one write.
    @discardableResult public func removeAll(where shouldRemove: (Element) -> Bool) -> Bool {
        validate()
        let kept = list.values[offset..<(offset + size)].filter { !shouldRemove($0) }
        if kept.count == size { return false }
        changed {
            var all = list.values
            all.replaceSubrange(offset..<(offset + size), with: kept)
            list.replaceAll(all)
            size = kept.count
        }
        return true
    }
    public func add(_ element: Element) { add(size, element) }
    public func add(_ index: Int, _ element: Element) {
        precondition(index >= 0 && index <= size, "index is out of bounds")
        changed { list.insert(element, at: offset + index); size += 1 }
    }
    public func addAll<S: Sequence>(_ elements: S) where S.Element == Element {
        let new = Array(elements)
        changed { list.addAll(at: offset + size, new); size += new.count }
    }
    @discardableResult public func remove(at index: Int) -> Element {
        precondition(index >= 0 && index < size, "index is out of bounds")
        var removed: Element!
        changed { removed = list.remove(at: offset + index); size -= 1 }
        return removed
    }
    public func clear() { changed { list.removeSubrange(offset..<(offset + size)); size = 0 } }
    public func subList(_ fromIndex: Int, _ toIndex: Int) -> SnapshotStateSubList<Element> {
        validate()
        precondition(fromIndex >= 0 && fromIndex <= toIndex && toIndex <= size, "fromIndex or toIndex are out of bounds")
        return list.subList(offset + fromIndex, offset + toIndex)
    }
}

public extension SnapshotStateSubList where Element: Equatable {
    /// Removes the first element equal to `element`.
    @discardableResult func remove(_ element: Element) -> Bool {
        guard let i = firstIndex(of: element) else { return false }
        remove(at: i)
        return true
    }
    @discardableResult func removeAll<S: Sequence>(_ elements: S) -> Bool where S.Element == Element {
        let gone = Array(elements)
        return removeAll { gone.contains($0) }
    }
    @discardableResult func retainAll<S: Sequence>(_ elements: S) -> Bool where S.Element == Element {
        let kept = Array(elements)
        return removeAll { !kept.contains($0) }
    }
    func containsAll<S: Sequence>(_ elements: S) -> Bool where S.Element == Element { elements.allSatisfy { contains($0) } }
}

/// `listIterator` of a `SnapshotStateSubList`. `next` and `previous` are nil at the ends.
public final class SnapshotStateSubListIterator<Element>: IteratorProtocol {
    private let view: SnapshotStateSubList<Element>
    private var cursor: Int

    init(_ view: SnapshotStateSubList<Element>, _ index: Int) {
        self.view = view
        cursor = index
    }

    public func hasNext() -> Bool { cursor < view.count }
    public func hasPrevious() -> Bool { cursor > 0 }
    public func nextIndex() -> Int { cursor }
    public func previousIndex() -> Int { cursor - 1 }
    public func next() -> Element? {
        guard hasNext() else { return nil }
        cursor += 1
        return view[cursor - 1]
    }
    public func previous() -> Element? {
        guard hasPrevious() else { return nil }
        cursor -= 1
        return view[cursor]
    }
}

/// `listIterator` of a `SnapshotStateList`. `next` and `previous` are nil at the ends.
public final class SnapshotStateListIterator<Element>: IteratorProtocol {
    private let list: SnapshotStateList<Element>
    private var cursor: Int
    /// What `set` and `remove` work on.
    private var last = -1
    private var modification: Int

    init(_ list: SnapshotStateList<Element>, _ index: Int) {
        self.list = list
        cursor = index
        modification = list.modification
    }

    private func validate() { precondition(list.modification == modification, "ConcurrentModificationException") }

    public func hasNext() -> Bool { validate(); return cursor < list.count }
    public func hasPrevious() -> Bool { validate(); return cursor > 0 }
    public func nextIndex() -> Int { cursor }
    public func previousIndex() -> Int { cursor - 1 }
    public func next() -> Element? {
        guard hasNext() else { return nil }
        last = cursor
        cursor += 1
        return list[last]
    }
    public func previous() -> Element? {
        guard hasPrevious() else { return nil }
        cursor -= 1
        last = cursor
        return list[last]
    }
    public func add(_ element: Element) {
        validate()
        list.insert(element, at: cursor)
        cursor += 1
        last = -1
        modification = list.modification
    }
    public func set(_ element: Element) {
        validate()
        precondition(last >= 0, "Cannot call set before the first call to next() or previous() or immediately after a call to add() or remove()")
        list[last] = element
        modification = list.modification
    }
    public func remove() {
        validate()
        precondition(last >= 0, "Cannot call remove before the first call to next() or previous() or immediately after a call to add() or remove()")
        list.remove(at: last)
        cursor = last
        last = -1
        modification = list.modification
    }
}
