#if canImport(UIKit) || os(Android) || os(Linux)
#if canImport(UIKit)
import Foundation
#else
import SwiftMultiplatformFoundation
#endif

/// What others point at without keeping it. The object empties its link when it goes.
///
/// A `weak` reference does the same, but from the first one on, Swift counts all of the object's references in a table beside it, which is
/// several times slower. Every element has a parent that is pointed at, so that was nearly every element and layer.
package protocol Linked: AnyObject { var link: NodeLink { get } }

/// Read and written on the thread that owns the tree, unlike `weak`: there its objects also go.
package final class NodeLink {
    /// Emptied in the object's `deinit`.
    unowned(unsafe) var own: AnyObject?
    /// Of an object that the app holds and may let go on another thread (a `GraphicsLayer`'s): truly weak.
    weak var shared: AnyObject?
    var object: AnyObject? { @inline(__always) get { own ?? shared } }
    var node: LayoutNode? { object as? LayoutNode }
}

/// An element in a list, not kept by it.
final class LinkedNode { @WeakNode var value: LayoutNode?; init(_ v: LayoutNode) { value = v } }

/// `weak` for elements and layers.
@propertyWrapper package struct WeakNode<T: Linked> {
    private var link: NodeLink?
    package init(wrappedValue: T?) { link = wrappedValue?.link }
    package var wrappedValue: T? {
        @inline(__always) get {
            guard let link else { return nil }
            assert(link.own == nil || Thread.isMainThread, "elements belong to the main thread")
            return link.object.map { unsafeDowncast($0, to: T.self) }
        }
        @inline(__always) set { link = newValue?.link }
    }
}
#endif
