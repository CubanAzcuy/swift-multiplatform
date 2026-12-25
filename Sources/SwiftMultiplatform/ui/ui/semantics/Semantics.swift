/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// androidx.compose.ui.semantics: SemanticsModifierNode, properties, actions, merging. The iOS bridge
// (AccessibilityBridge.swift) turns the tree into UIAccessibilityElements.

public enum LiveRegionMode: Equatable { case polite, assertive
    public static let Polite = LiveRegionMode.polite, Assertive = LiveRegionMode.assertive
}

public struct ProgressBarRangeInfo: Equatable {
    public var current: Float
    public var range: ClosedRange<Float>
    public var steps: Int
    public init(_ current: Float, _ range: ClosedRange<Float> = 0...1, steps: Int = 0) {
        self.current = current; self.range = range; self.steps = steps
    }
    public static let Indeterminate = ProgressBarRangeInfo(0, 0...0)
}

public struct CollectionInfo: Equatable {
    public var rowCount: Int
    public var columnCount: Int
    public init(rowCount: Int, columnCount: Int) { self.rowCount = rowCount; self.columnCount = columnCount }
}

public struct CollectionItemInfo: Equatable {
    public var rowIndex: Int, rowSpan: Int, columnIndex: Int, columnSpan: Int
    public init(rowIndex: Int, rowSpan: Int = 1, columnIndex: Int, columnSpan: Int = 1) {
        self.rowIndex = rowIndex; self.rowSpan = rowSpan; self.columnIndex = columnIndex; self.columnSpan = columnSpan
    }
}

/// Compose's AccessibilityAction.
public struct AccessibilityAction<F> {
    public let label: String?
    public let action: F
}

public struct CustomAccessibilityAction {
    public let label: String
    public let action: () -> Bool
    public init(label: String, action: @escaping () -> Bool) { self.label = label; self.action = action }
}

/// Properties and actions of one semantics node (Compose's SemanticsConfiguration, used as the
/// SemanticsPropertyReceiver in `Modifier.semantics { }`).
public final class SemanticsPropertyReceiver {
    public var contentDescription: String?
    /// Text content (Text composables add theirs; merged from descendants).
    public var text: [String] = []
    public var stateDescription: String?
    public var role: Role?
    public var isHeading = false
    public var selected: Bool?
    public var toggleableState: ToggleableState?
    public var isDisabled = false
    public var progressBarRangeInfo: ProgressBarRangeInfo?
    public var editableText: String?
    public var textSelectionRange: Range<Int>?
    public var paneTitle: String?
    public var liveRegion: LiveRegionMode?
    public var traversalIndex: Float = 0
    public var isTraversalGroup = false
    /// Compose's `selectableGroup()`: a group of options of which one is chosen.
    public var isSelectableGroup = false
    public var testTag: String?
    public var isHiddenFromAccessibility = false
    public var focused: Bool?
    public var collectionInfo: CollectionInfo?
    public var collectionItemInfo: CollectionItemInfo?
    public var error: String?
    /// UIAccessibility's hint, read after a pause (`Modifier.help`).
    var hint: String?
    public var isPassword = false
    /// What a text field shows while empty, and which kind of field UIKit's clients take it for.
    public var textPlaceholder: String?
    public var isSearchField = false
    public var isMultilineText = false
    /// iOS Large Content Viewer (`showsLargeContentViewer`): shown on long press at accessibility text sizes.
    public var largeContent: LargeContent?

    public var onClick: AccessibilityAction<() -> Bool>?
    public var onLongClick: AccessibilityAction<() -> Bool>?
    public var scrollBy: AccessibilityAction<(CGFloat, CGFloat) -> Bool>?
    /// The container starts at the bottom or the right (ScrollAxisRange.reverseScrolling, or right to left).
    var scrollMirrored: Bool?
    /// Scrolls the way the screen counts: down and to the right.
    func scrollOnScreen(_ dx: CGFloat, _ dy: CGFloat) -> Bool {
        let sign: CGFloat = scrollMirrored == true ? -1 : 1
        return scrollBy?.action(sign * dx, sign * dy) ?? false
    }
    public var scrollToIndex: AccessibilityAction<(Int) -> Bool>?
    /// The index of the item with this key in a lazy layout, -1 when there is none (Compose's indexForKey).
    public var indexForKey: ((AnyHashable) -> Int)?
    public var setProgress: AccessibilityAction<(Float) -> Bool>?
    public var dismiss: AccessibilityAction<() -> Bool>?
    public var expand: AccessibilityAction<() -> Bool>?
    public var collapse: AccessibilityAction<() -> Bool>?
    public var setText: AccessibilityAction<(String) -> Bool>?
    /// Appends the layouts of the node's text; true if there is one.
    public var getTextLayoutResult: AccessibilityAction<(inout [TextLayoutResult]) -> Bool>?
    /// Text shown in the place of the node's own (a translation), and whether it is showing now.
    public var textSubstitution: AnnotatedString?
    public var isShowingTextSubstitution: Bool?
    public var setTextSubstitution: AccessibilityAction<(AnnotatedString) -> Bool>?
    public var showTextSubstitution: AccessibilityAction<(Bool) -> Bool>?
    public var clearTextSubstitution: AccessibilityAction<() -> Bool>?
    public func getTextLayoutResult(label: String? = nil, action: @escaping (inout [TextLayoutResult]) -> Bool) { getTextLayoutResult = AccessibilityAction(label: label, action: action) }
    public func setTextSubstitution(label: String? = nil, action: @escaping (AnnotatedString) -> Bool) { setTextSubstitution = AccessibilityAction(label: label, action: action) }
    public func showTextSubstitution(label: String? = nil, action: @escaping (Bool) -> Bool) { showTextSubstitution = AccessibilityAction(label: label, action: action) }
    public func clearTextSubstitution(label: String? = nil, action: @escaping () -> Bool) { clearTextSubstitution = AccessibilityAction(label: label, action: action) }
    /// In place of the selection, or where the caret is.
    public var insertTextAtCursor: AccessibilityAction<(String) -> Bool>?
    public var setSelection: AccessibilityAction<(Int, Int, Bool) -> Bool>?
    public var requestFocus: AccessibilityAction<() -> Bool>?
    public var onImeAction: AccessibilityAction<() -> Bool>?
    public var copyText: AccessibilityAction<() -> Bool>?
    public var cutText: AccessibilityAction<() -> Bool>?
    public var pasteText: AccessibilityAction<() -> Bool>?
#if os(Android) || os(Linux)
    /// Compose's page actions of a pager (Android 10 and later).
    public var pageUp: AccessibilityAction<() -> Bool>?
    public var pageDown: AccessibilityAction<() -> Bool>?
    public var pageLeft: AccessibilityAction<() -> Bool>?
    public var pageRight: AccessibilityAction<() -> Bool>?
    /// SemanticsProperties.android.kt: test tags below this node become Android resource ids.
    public var testTagsAsResourceId: Bool?
    public var accessibilityClassName: String?
    public var fillableData: FillableData?
    public var onFillData: AccessibilityAction<(FillableData) -> Bool>?
    public var onAutofillText: AccessibilityAction<(String) -> Bool>?
    public func onFillData(label: String? = nil, action: @escaping (FillableData) -> Bool) { onFillData = AccessibilityAction(label: label, action: action) }
    public func onAutofillText(label: String? = nil, action: @escaping (String) -> Bool) { onAutofillText = AccessibilityAction(label: label, action: action) }
    public func pageUp(label: String? = nil, action: @escaping () -> Bool) { pageUp = AccessibilityAction(label: label, action: action) }
    public func pageDown(label: String? = nil, action: @escaping () -> Bool) { pageDown = AccessibilityAction(label: label, action: action) }
    public func pageLeft(label: String? = nil, action: @escaping () -> Bool) { pageLeft = AccessibilityAction(label: label, action: action) }
    public func pageRight(label: String? = nil, action: @escaping () -> Bool) { pageRight = AccessibilityAction(label: label, action: action) }
#endif
    /// What a field holds, for autofill (`Modifier.contentType`).
    public var contentType: ContentType?
    public var contentDataType: ContentDataType?
    /// The text inside a text field: the field itself says what it holds.
    var isInsideField = false
    public var customActions: [CustomAccessibilityAction] = []
    /// Chain position of the first modifier that declared semantics: the node's bounds are that
    /// modifier's (Compose: a semantics modifier after `padding` excludes the padding).
    var boundsElementIndex: Int?

    var isMergingSemanticsOfDescendants = false
    var isClearingSemantics = false
    var hasAnything = false

    init() {}

    // Compose's receiver functions.
    public func heading() { isHeading = true }
    public func disabled() { isDisabled = true }
    public func password() { isPassword = true }
    public func hideFromAccessibility() { isHiddenFromAccessibility = true }
    public func invisibleToUser() { isHiddenFromAccessibility = true }
    public func onClick(label: String? = nil, action: @escaping () -> Bool) { onClick = AccessibilityAction(label: label, action: action) }
    public func onLongClick(label: String? = nil, action: @escaping () -> Bool) { onLongClick = AccessibilityAction(label: label, action: action) }
    public func scrollBy(label: String? = nil, action: @escaping (CGFloat, CGFloat) -> Bool) { scrollBy = AccessibilityAction(label: label, action: action) }
    public func scrollToIndex(label: String? = nil, action: @escaping (Int) -> Bool) { scrollToIndex = AccessibilityAction(label: label, action: action) }
    public func setProgress(label: String? = nil, action: @escaping (Float) -> Bool) { setProgress = AccessibilityAction(label: label, action: action) }
    public func dismiss(label: String? = nil, action: @escaping () -> Bool) { dismiss = AccessibilityAction(label: label, action: action) }
    public func expand(label: String? = nil, action: @escaping () -> Bool) { expand = AccessibilityAction(label: label, action: action) }
    public func collapse(label: String? = nil, action: @escaping () -> Bool) { collapse = AccessibilityAction(label: label, action: action) }
    public func setText(label: String? = nil, action: @escaping (String) -> Bool) { setText = AccessibilityAction(label: label, action: action) }
    public func insertTextAtCursor(label: String? = nil, action: @escaping (String) -> Bool) { insertTextAtCursor = AccessibilityAction(label: label, action: action) }
    public func setSelection(label: String? = nil, action: @escaping (Int, Int, Bool) -> Bool) { setSelection = AccessibilityAction(label: label, action: action) }
    public func onImeAction(label: String? = nil, action: @escaping () -> Bool) { onImeAction = AccessibilityAction(label: label, action: action) }
    public func copyText(label: String? = nil, action: @escaping () -> Bool) { copyText = AccessibilityAction(label: label, action: action) }
    public func cutText(label: String? = nil, action: @escaping () -> Bool) { cutText = AccessibilityAction(label: label, action: action) }
    public func pasteText(label: String? = nil, action: @escaping () -> Bool) { pasteText = AccessibilityAction(label: label, action: action) }
    public func requestFocus(label: String? = nil, action: @escaping () -> Bool) { requestFocus = AccessibilityAction(label: label, action: action) }

    var isEmptyForAccessibility: Bool {
        contentDescription == nil && text.isEmpty && stateDescription == nil && role == nil && !isHeading
            && selected == nil && toggleableState == nil && progressBarRangeInfo == nil && editableText == nil
            && paneTitle == nil && onClick == nil && onLongClick == nil && setProgress == nil && customActions.isEmpty
            && dismiss == nil && expand == nil && collapse == nil && setText == nil && scrollBy == nil
            && collectionInfo == nil && testTag == nil
    }

    /// Takes over what a descendant says (Compose's mergeChild): texts add up, of the rest its own goes first. A role, a tag and
    /// being hidden stay with whom they were given to.
    func absorb(_ c: SemanticsPropertyReceiver) {
        if let d = c.contentDescription { contentDescription = contentDescription.map { "\($0), \(d)" } ?? d }
        text += c.text
        customActions += c.customActions
        func take<T>(_ k: ReferenceWritableKeyPath<SemanticsPropertyReceiver, T?>) { if self[keyPath: k] == nil { self[keyPath: k] = c[keyPath: k] } }
        func take(_ k: ReferenceWritableKeyPath<SemanticsPropertyReceiver, Bool>) { if c[keyPath: k] { self[keyPath: k] = true } }
        take(\.stateDescription); take(\.toggleableState); take(\.selected); take(\.progressBarRangeInfo); take(\.editableText); take(\.textSelectionRange)
        take(\.liveRegion); take(\.focused); take(\.collectionInfo); take(\.collectionItemInfo); take(\.error); take(\.hint); take(\.textPlaceholder); take(\.largeContent)
        take(\.isHeading); take(\.isDisabled); take(\.isPassword); take(\.isTraversalGroup); take(\.isSelectableGroup); take(\.isSearchField); take(\.isMultilineText)
        take(\.onClick); take(\.onLongClick); take(\.scrollBy); take(\.scrollMirrored); take(\.scrollToIndex); take(\.indexForKey); take(\.setProgress); take(\.dismiss); take(\.expand); take(\.collapse)
        take(\.getTextLayoutResult); take(\.textSubstitution); take(\.isShowingTextSubstitution); take(\.setTextSubstitution); take(\.showTextSubstitution); take(\.clearTextSubstitution)
        take(\.setText); take(\.insertTextAtCursor); take(\.setSelection); take(\.requestFocus); take(\.onImeAction); take(\.copyText); take(\.cutText); take(\.pasteText)
        #if os(Android) || os(Linux)
        take(\.pageUp); take(\.pageDown); take(\.pageLeft); take(\.pageRight); take(\.onFillData); take(\.onAutofillText)
        #endif
    }
}

#if canImport(UIKit)
public typealias PlatformImage = UIImage
#else
public typealias PlatformImage = ImageBitmap
#endif

/// What the Large Content Viewer shows for an element (UIKit's `UILargeContentViewerItem`).
public struct LargeContent {
    /// nil: the element's text / content description.
    public var title: String?
    public var image: PlatformImage?
    public var scalesLargeContentImage: Bool
    public init(title: String? = nil, image: PlatformImage? = nil, scalesLargeContentImage: Bool = true) {
        self.title = title; self.image = image; self.scalesLargeContentImage = scalesLargeContentImage
    }
}

public typealias SemanticsConfiguration = SemanticsPropertyReceiver

/// Compose's SemanticsModifierNode.
public protocol SemanticsModifierNode: ModifierNode {
    var shouldMergeDescendantSemantics: Bool { get }
    var shouldClearDescendantSemantics: Bool { get }
    func applySemantics(_ receiver: SemanticsPropertyReceiver)
}
public extension SemanticsModifierNode {
    var shouldMergeDescendantSemantics: Bool { false }
    var shouldClearDescendantSemantics: Bool { false }
}

final class CoreSemanticsNode: ModifierNode, SemanticsModifierNode {
    var merge: Bool
    var clear: Bool
    var block: (SemanticsPropertyReceiver) -> Void
    init(merge: Bool, clear: Bool, block: @escaping (SemanticsPropertyReceiver) -> Void) {
        self.merge = merge; self.clear = clear; self.block = block
    }
    var shouldMergeDescendantSemantics: Bool { merge }
    var shouldClearDescendantSemantics: Bool { clear }
    func applySemantics(_ receiver: SemanticsPropertyReceiver) { block(receiver) }
}

struct SemanticsElement: ModifierNodeElement {
    let merge: Bool
    let clear: Bool
    let block: Lambda<(SemanticsPropertyReceiver) -> Void>
    /// The memoized box is reused per call site; its generation changes when recomposition passed a new
    /// closure (Compose compares the lambda instance). Without it a slider's value or a toggle's state
    /// never reached accessibility after the first composition.
    let generation: Int
    init(merge: Bool, clear: Bool, block: Lambda<(SemanticsPropertyReceiver) -> Void>) {
        self.merge = merge; self.clear = clear; self.block = block; generation = block.generation
    }
    func create() -> CoreSemanticsNode { CoreSemanticsNode(merge: merge, clear: clear, block: { [block] in block.fn($0) }) }
    func update(_ node: CoreSemanticsNode) {
        node.merge = merge; node.clear = clear
        node.block = { [block] in block.fn($0) }
        node.invalidateSemantics()
    }
}

public extension Modifier {
    /// Compose's `Modifier.semantics(mergeDescendants) { … }`.
    func semantics(mergeDescendants: Bool = false,
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                   _ properties: @escaping (SemanticsPropertyReceiver) -> Void) -> Modifier {
        then(SemanticsElement(merge: mergeDescendants, clear: false, block: memoLambda(file, line, column, properties)))
    }
    /// Compose's `clearAndSetSemantics { }`: descendants' semantics are replaced by these.
    func clearAndSetSemantics(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                              _ properties: @escaping (SemanticsPropertyReceiver) -> Void) -> Modifier {
        then(SemanticsElement(merge: false, clear: true, block: memoLambda(file, line, column, properties)))
    }
    /// `testTag` (UI tests find elements by it; also the accessibilityIdentifier).
    func testTag(_ tag: String) -> Modifier { semantics { $0.testTag = tag } }
}

// MARK: - Tree

/// One node of the semantics tree (Compose's SemanticsNode).
public final class SemanticsNode {
    public let config: SemanticsPropertyReceiver
    public internal(set) var children: [SemanticsNode] = []
    /// Bounds in the ComposeView's coordinates.
    public let boundsInRoot: CGRect
    weak var layoutNode: LayoutNode?
    let id: ObjectIdentifier
    init(config: SemanticsPropertyReceiver, bounds: CGRect, layoutNode: LayoutNode) {
        self.config = config; boundsInRoot = bounds; self.layoutNode = layoutNode; id = ObjectIdentifier(layoutNode)
    }
}

extension LayoutNode {
    /// Semantics declared on this node's chain (explicit modifiers and implicit ones: text, clickable,
    /// scroll, focus), or nil when it declares nothing.
    /// From the inside out, as Compose: what an outer modifier says counts, and `clearAndSetSemantics` clears what is inside it.
    func ownSemantics() -> SemanticsPropertyReceiver? {
        var c = SemanticsPropertyReceiver()
        var any = false, outermost: Int?, merging: Int?
        if case .lazyColumn = kind, let host = lazyHost {
            c.collectionInfo = host.collectionInfo
            if let s = host.state {
                let vertical = host.vertical, count = host.itemCount
                c.scrollMirrored = s.isMirrored
                c.scrollBy { dx, dy in s.scrollBy(vertical ? dy : dx); return true }
                c.scrollToIndex { i in
                    guard i >= 0, i < count else { return false }
                    s.scrollToItem(i); return true
                }
                c.indexForKey = { [weak host] in host?.indexForKey($0) ?? -1 }
            }
            any = true
        }
        if case .text = kind, let t = text {
            outermost = modifier.elements.count
            c.text.append(t.string)
            textNodeSemantics(c)
            any = true
        }
        for (k, e) in modifier.elements.enumerated().reversed() {
            switch e {
            case let .clickable(cb, enabled, label, role):
                outermost = k; merging = k
                c.onClick(label: label) { cb(); return true }
                if let role { c.role = role } else if c.role == nil { c.role = .button }
                if !enabled { c.disabled() }
                c.isMergingSemanticsOfDescendants = true
                any = true
            case .onTap(let l):
                outermost = k
                let r = elementRect(k)
                if c.onClick == nil { c.onClick { l.fn(CGPoint(x: r.width / 2, y: r.height / 2)); return true } }
                any = true
            case let .scroll(state, vertical):
                c.scrollMirrored = state.isMirrored
                c.scrollBy { dx, dy in state.scrollBy(vertical ? dy : dx); return true }
                any = true
            case .node:
                for m in (slots[k]?.custom?.flattened ?? []).reversed() {
                    if let s = m as? SemanticsModifierNode {
                        outermost = k
                        if s.shouldClearDescendantSemantics { c = SemanticsPropertyReceiver(); c.isClearingSemantics = true; merging = nil }
                        if s.shouldMergeDescendantSemantics { c.isMergingSemanticsOfDescendants = true; merging = k }
                        s.applySemantics(c)
                        any = true
                    }
                    if let f = m as? FocusTargetNode, f.canFocus {
                        c.focused = f.focusState.isFocused
                        c.requestFocus { f.requestFocus() }
                    }
                }
            default: break
            }
        }
        c.boundsElementIndex = merging ?? outermost
        if let p = parent, case .lazyColumn = p.kind, let info = p.lazyHost?.collectionItemInfo(for: self) {
            c.collectionItemInfo = info
            any = true
        }
        return any ? c : nil
    }

    /// Live bounds of this node's semantics in the view (follows placement-only moves).
    func semanticsRect(_ c: SemanticsPropertyReceiver) -> CGRect {
        guard let k = c.boundsElementIndex else { return frame }
        return elementRect(k)
    }

    /// Builds the semantics subtree. Merging nodes absorb their non-merging descendants.
    func semanticsNodes() -> [SemanticsNode] {
        if isOverlay == false, frame.isEmpty, children.isEmpty { return [] }
        guard let own = ownSemantics() else {
            return drawOrder.flatMap { $0.semanticsNodes() }
        }
        let node = SemanticsNode(config: own, bounds: semanticsRect(own), layoutNode: self)
        if own.isClearingSemantics { return [node] }
        if own.isMergingSemanticsOfDescendants {
            func absorb(_ n: LayoutNode) {
                for ch in n.drawOrder {
                    if let s = ch.ownSemantics() {
                        if s.isMergingSemanticsOfDescendants || s.onClick != nil {
                            node.children += ch.semanticsNodes()
                            continue
                        }
                        own.absorb(s)
                        if s.isClearingSemantics { continue }
                    }
                    absorb(ch)
                }
            }
            absorb(self)
        } else {
            node.children = drawOrder.flatMap { $0.semanticsNodes() }
        }
        return [node]
    }
}
#endif
