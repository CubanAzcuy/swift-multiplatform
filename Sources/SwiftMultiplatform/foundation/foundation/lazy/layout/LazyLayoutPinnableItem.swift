/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. The list of pinned items is the count each slot of LazyListHost keeps.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What an item of a lazy list gives to its content as `LocalPinnableContainer`. It pins the item of the list outside too.
final class LazyListPinnableItem: PinnableContainer {
    private(set) weak var host: LazyListHost?
    @WeakNode private var root: LayoutNode?
    var parent: PinnableContainer?
    init(_ host: LazyListHost, _ root: LayoutNode) { self.host = host; self.root = root }

    private final class Handle: PinnedHandle {
        var release_: (() -> Void)?
        init(_ r: @escaping () -> Void) { release_ = r }
        func release() { let r = release_; release_ = nil; r?() }
    }
    func pin() -> PinnedHandle {
        let own = root.flatMap { host?.pin($0) }, outer = parent?.pin()
        return Handle { own?(); outer?.release() }
    }
}

/// What a custom lazy layout keeps composed: its measure reads this and measures these items too.
public final class LazyLayoutPinnedItemList: RandomAccessCollection {
    private let items = SnapshotStateList<LazyLayoutPinnedItem>()
    public init() {}
    #if os(Android) || canImport(UIKit)
    deinit { releaseKeptViews(of: ObjectIdentifier(self)) }      // its layout left
    #endif
    public var startIndex: Int { 0 }
    public var endIndex: Int { items.count }
    public subscript(i: Int) -> LazyLayoutPinnedItem { items[i] }
    func pin(_ item: LazyLayoutPinnedItem) { items.append(item) }
    func release(_ item: LazyLayoutPinnedItem) { items.removeAll { $0 === item } }
}
public protocol LazyLayoutPinnedItem: AnyObject {
    var key: AnyHashable? { get }
    var index: Int { get }
}

/// Wraps an item of a custom lazy layout so that its content can ask to be kept (`LocalPinnableContainer`).
public func LazyLayoutPinnableItem(key: AnyHashable?, index: Int, pinnedItemList: LazyLayoutPinnedItemList,
                                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                   content: @escaping () -> Void) {
    let list = AnyHashable(ObjectIdentifier(pinnedItemList))
    let item: PinnableItem = remember(AnyHashable(key), list, file: file, line: line, column: column, calculation: { PinnableItem(key, pinnedItemList) })
    item.index = index
    item.parent = LocalPinnableContainer.current
    DisposableEffect(AnyHashable(ObjectIdentifier(item)), file: file, line: line, column: column, effect: { () -> (() -> Void) in
        return { item.dispose() }
    })
    CompositionLocalProvider(LocalPinnableContainer.provides(item), content: content)
}

private final class PinnableItem: PinnableContainer, PinnedHandle, LazyLayoutPinnedItem {
    let key: AnyHashable?
    var index = -1
    let list: LazyLayoutPinnedItemList
    private var pins = 0, isDisposed = false
    private var parentHandle: PinnedHandle?
    var parent: PinnableContainer? {
        didSet {
            guard parent !== oldValue, pins > 0 else { return }
            parentHandle?.release()
            parentHandle = parent?.pin()
        }
    }
    init(_ key: AnyHashable?, _ list: LazyLayoutPinnedItemList) { self.key = key; self.list = list }
    func pin() -> PinnedHandle {
        precondition(!isDisposed, "Pin should not be called on an already disposed item")
        if pins == 0 { list.pin(self); parentHandle = parent?.pin() }
        pins += 1
        return self
    }
    func release() {
        if isDisposed { return }
        precondition(pins > 0, "Release should only be called once")
        pins -= 1
        if pins == 0 { unpin() }
    }
    func dispose() { isDisposed = true; pins = 0; unpin() }
    private func unpin() { list.release(self); parentHandle?.release(); parentHandle = nil }
}

#if os(Android) || canImport(UIKit)
/// The lazy layout that reuses the content around `pinnable`: what it keeps for reuse goes when that leaves.
func reuseOwner(_ pinnable: PinnableContainer?) -> AnyObject? {
    if let item = pinnable as? LazyListPinnableItem { return item.host }
    return (pinnable as? PinnableItem)?.list
}
#endif
#endif
