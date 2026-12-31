/*
 * Copyright 2019 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: translated from Kotlin; the receiver properties are members of SemanticsConfiguration. Text is also offered as String.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The type of a key without its value type, for walking a configuration.
public class AnySemanticsPropertyKey: CustomStringConvertible, @unchecked Sendable {
    public let name: String
    let isImportantForAccessibility: Bool
    let accessibilityExtraKey: String?
    init(name: String, isImportantForAccessibility: Bool, accessibilityExtraKey: String?) {
        self.name = name; self.isImportantForAccessibility = isImportantForAccessibility; self.accessibilityExtraKey = accessibilityExtraKey
    }
    func mergeValues(_ parent: Any?, _ child: Any) -> Any? { parent ?? child }
    public var description: String { "AccessibilityKey: \(name)" }
}

public final class SemanticsPropertyKey<T>: AnySemanticsPropertyKey, @unchecked Sendable {
    private let mergePolicy: (T?, T) -> T?
    public init(name: String, mergePolicy: @escaping (T?, T) -> T? = { parent, child in parent ?? child }) {
        self.mergePolicy = mergePolicy
        super.init(name: name, isImportantForAccessibility: false, accessibilityExtraKey: nil)
    }
    /// Android: the value also goes to services as extra data under this name.
    public init(name: String, accessibilityExtraKey: String, mergePolicy: @escaping (T?, T) -> T? = { parent, _ in parent }) {
        self.mergePolicy = mergePolicy
        super.init(name: name, isImportantForAccessibility: false, accessibilityExtraKey: accessibilityExtraKey)
    }
    init(name: String, important: Bool, mergePolicy: @escaping (T?, T) -> T? = { parent, child in parent ?? child }) {
        self.mergePolicy = mergePolicy
        super.init(name: name, isImportantForAccessibility: important, accessibilityExtraKey: nil)
    }
    public func merge(_ parentValue: T?, _ childValue: T) -> T? { mergePolicy(parentValue, childValue) }
    override func mergeValues(_ parent: Any?, _ child: Any) -> Any? { merge(parent.map { $0 as! T }, child as! T) }
}

private func accessibilityKey<T>(_ name: String, _ merge: @escaping (T?, T) -> T? = { p, c in p ?? c }) -> SemanticsPropertyKey<T> {
    SemanticsPropertyKey(name: name, important: true, mergePolicy: merge)
}
/// Only the parent's own value counts.
private func ownKey<T>(_ name: String, important: Bool = false) -> SemanticsPropertyKey<T> {
    SemanticsPropertyKey(name: name, important: important, mergePolicy: { p, _ in p })
}
private func unmergeableKey(_ name: String, _ message: String) -> SemanticsPropertyKey<Void> {
    accessibilityKey(name) { parent, child in
        // Android and Linux fail as Compose does; on Apple platforms VoiceOver keeps the parent's.
        #if canImport(UIKit)
        return parent ?? child
        #else
        preconditionFailure(message)
        #endif
    }
}

public struct AccessibilityAction<F>: AnyAccessibilityAction, Equatable {
    /// The same label, and the same lambda with the same captures.
    public static func == (a: Self, b: Self) -> Bool { a.label == b.label && SameFunction(a.action) == SameFunction(b.action) }
    public let label: String?
    public let action: F?
    public init(label: String?, action: F?) { self.label = label; self.action = action }
    public func filled(from other: Any) -> Any {
        guard let o = other as? AccessibilityAction<F> else { return self }
        return AccessibilityAction(label: label ?? o.label, action: action ?? o.action)
    }
}
public protocol AnyAccessibilityAction { func filled(from other: Any) -> Any }

private func actionKey<F>(_ name: String) -> SemanticsPropertyKey<AccessibilityAction<F>> {
    accessibilityKey(name) { parent, child in
        AccessibilityAction(label: parent?.label ?? child.label, action: parent?.action ?? child.action)
    }
}

public struct CustomAccessibilityAction: Equatable {
    public let label: String
    public let action: () -> Bool
    public static func == (a: Self, b: Self) -> Bool { a.label == b.label && closuresEqual(in: Held(action: a.action), Held(action: b.action)) }
    private struct Held { let action: () -> Bool }
    public init(label: String, action: @escaping () -> Bool) { self.label = label; self.action = action }
}

public enum LiveRegionMode: Equatable { case polite, assertive
    public static let Polite = LiveRegionMode.polite, Assertive = LiveRegionMode.assertive
}

public struct ProgressBarRangeInfo: Equatable {
    public var current: Float
    public var range: ClosedRange<Float>
    public var steps: Int
    public init(_ current: Float, _ range: ClosedRange<Float> = 0...1, steps: Int = 0) {
        precondition(!current.isNaN, "current must not be NaN")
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

public struct ScrollAxisRange {
    public let value: () -> Float
    public let maxValue: () -> Float
    public let reverseScrolling: Bool
    public init(value: @escaping () -> Float, maxValue: @escaping () -> Float, reverseScrolling: Bool = false) {
        self.value = value; self.maxValue = maxValue; self.reverseScrolling = reverseScrolling
    }
}

public struct InputTextSuggestionState: Equatable {
    public var isCommittedByInputMethodEditor: Bool
    public var isTransliterationSuggestionSelected: Bool
    public init(isCommittedByInputMethodEditor: Bool = false, isTransliterationSuggestionSelected: Bool = false) {
        self.isCommittedByInputMethodEditor = isCommittedByInputMethodEditor
        self.isTransliterationSuggestionSelected = isTransliterationSuggestionSelected
    }
}

// The names of the value types, which the keys below would hide inside the enum.
public typealias ProgressInfo = ProgressBarRangeInfo
public typealias CollectionValue = CollectionInfo
public typealias CollectionItemValue = CollectionItemInfo
public typealias ContentTypeValue = ContentType
public typealias ContentDataTypeValue = ContentDataType
public typealias FillableValue = FillableData
public typealias RoleValue = Role
public typealias ImeActionValue = ImeAction
public typealias ToggleableValue = ToggleableState
public typealias SuggestionValue = InputTextSuggestionState
public typealias ShapeValue = Shape

public enum SemanticsProperties {
    public static let ContentDescription: SemanticsPropertyKey<[String]> = accessibilityKey("ContentDescription") { p, c in p.map { $0 + c } ?? c }
    public static let StateDescription: SemanticsPropertyKey<String> = accessibilityKey("StateDescription")
    public static let ProgressBarRangeInfo: SemanticsPropertyKey<ProgressInfo> = accessibilityKey("ProgressBarRangeInfo")
    public static let PaneTitle: SemanticsPropertyKey<String> = accessibilityKey("PaneTitle") { parent, child in
        #if canImport(UIKit)
        return parent ?? child
        #else
        preconditionFailure("merge function called on unmergeable property PaneTitle.")
        #endif
    }
    public static let SelectableGroup: SemanticsPropertyKey<Void> = accessibilityKey("SelectableGroup")
    public static let CollectionInfo: SemanticsPropertyKey<CollectionValue> = accessibilityKey("CollectionInfo")
    public static let CollectionItemInfo: SemanticsPropertyKey<CollectionItemValue> = accessibilityKey("CollectionItemInfo")
    public static let Heading: SemanticsPropertyKey<Void> = accessibilityKey("Heading")
    public static let TextEntryKey: SemanticsPropertyKey<Void> = accessibilityKey("TextEntryKey")
    public static let Disabled: SemanticsPropertyKey<Void> = accessibilityKey("Disabled")
    public static let LiveRegion: SemanticsPropertyKey<LiveRegionMode> = accessibilityKey("LiveRegion")
    public static let Focused: SemanticsPropertyKey<Bool> = accessibilityKey("Focused")
    public static let IsContainer: SemanticsPropertyKey<Bool> = accessibilityKey("IsContainer")
    public static let IsTraversalGroup = SemanticsPropertyKey<Bool>(name: "IsTraversalGroup")
    public static let IsSensitiveData = SemanticsPropertyKey<Bool>(name: "IsSensitiveData")
    public static let InvisibleToUser: SemanticsPropertyKey<Void> = ownKey("InvisibleToUser")
    public static let HideFromAccessibility: SemanticsPropertyKey<Void> = ownKey("HideFromAccessibility")
    public static let ContentType: SemanticsPropertyKey<ContentTypeValue> = ownKey("ContentType")
    public static let ContentDataType: SemanticsPropertyKey<ContentDataTypeValue> = ownKey("ContentDataType")
    public static let FillableData: SemanticsPropertyKey<FillableValue> = ownKey("FillableData")
    public static let TraversalIndex: SemanticsPropertyKey<Float> = ownKey("TraversalIndex")
    public static let HintText: SemanticsPropertyKey<String> = accessibilityKey("HintText")
    public static let HorizontalScrollAxisRange: SemanticsPropertyKey<ScrollAxisRange> = accessibilityKey("HorizontalScrollAxisRange")
    public static let VerticalScrollAxisRange: SemanticsPropertyKey<ScrollAxisRange> = accessibilityKey("VerticalScrollAxisRange")
    public static let IsPopup = unmergeableKey("IsPopup", "merge function called on unmergeable property IsPopup. A popup should not be a child of a clickable/focusable node.")
    public static let IsDialog = unmergeableKey("IsDialog", "merge function called on unmergeable property IsDialog. A dialog should not be a child of a clickable/focusable node.")
    public static let Role: SemanticsPropertyKey<RoleValue> = ownKey("Role", important: true)
    public static let TestTag: SemanticsPropertyKey<String> = ownKey("TestTag")
    public static let LinkTestMarker: SemanticsPropertyKey<Void> = ownKey("LinkTestMarker")
    public static let Text: SemanticsPropertyKey<[AnnotatedString]> = accessibilityKey("Text") { p, c in p.map { $0 + c } ?? c }
    public static let TextSubstitution = SemanticsPropertyKey<AnnotatedString>(name: "TextSubstitution")
    public static let IsShowingTextSubstitution = SemanticsPropertyKey<Bool>(name: "IsShowingTextSubstitution")
    public static let InputText: SemanticsPropertyKey<AnnotatedString> = accessibilityKey("InputText")
    public static let EditableText: SemanticsPropertyKey<AnnotatedString> = accessibilityKey("EditableText")
    public static let TextSelectionRange: SemanticsPropertyKey<TextRange> = accessibilityKey("TextSelectionRange")
    public static let TextCompositionRange: SemanticsPropertyKey<TextRange?> = accessibilityKey("TextCompositionRange")
    public static let ImeAction: SemanticsPropertyKey<ImeActionValue> = accessibilityKey("ImeAction")
    public static let Selected: SemanticsPropertyKey<Bool> = accessibilityKey("Selected")
    public static let ToggleableState: SemanticsPropertyKey<ToggleableValue> = accessibilityKey("ToggleableState")
    public static let InputTextSuggestionState: SemanticsPropertyKey<SuggestionValue> = accessibilityKey("InputTextSuggestionState")
    public static let Password: SemanticsPropertyKey<Void> = accessibilityKey("Password")
    public static let IsPasswordObfuscated: SemanticsPropertyKey<Bool> = accessibilityKey("IsPasswordObfuscated")
    public static let Error: SemanticsPropertyKey<String> = accessibilityKey("Error")
    public static let IndexForKey = SemanticsPropertyKey<(AnyHashable) -> Int>(name: "IndexForKey")
    public static let IsEditable = SemanticsPropertyKey<Bool>(name: "IsEditable")
    public static let MaxTextLength = SemanticsPropertyKey<Int>(name: "MaxTextLength")
    public static let BackgroundColor: SemanticsPropertyKey<ColorProducer> = ownKey("BackgroundColor")
    public static let Shape: SemanticsPropertyKey<ShapeValue> = ownKey("Shape")
}

public enum SemanticsActions {
    public static let GetTextLayoutResult: SemanticsPropertyKey<AccessibilityAction<(inout [TextLayoutResult]) -> Bool>> = actionKey("GetTextLayoutResult")
    public static let OnClick: SemanticsPropertyKey<AccessibilityAction<() -> Bool>> = actionKey("OnClick")
    public static let OnLongClick: SemanticsPropertyKey<AccessibilityAction<() -> Bool>> = actionKey("OnLongClick")
    public static let ScrollBy: SemanticsPropertyKey<AccessibilityAction<(CGFloat, CGFloat) -> Bool>> = actionKey("ScrollBy")
    public static let ScrollToIndex: SemanticsPropertyKey<AccessibilityAction<(Int) -> Bool>> = actionKey("ScrollToIndex")
    public static let OnAutofillText: SemanticsPropertyKey<AccessibilityAction<(String) -> Bool>> = actionKey("OnAutofillText")
    public static let OnFillData: SemanticsPropertyKey<AccessibilityAction<(FillableValue) -> Bool>> = actionKey("OnFillData")
    public static let SetProgress: SemanticsPropertyKey<AccessibilityAction<(Float) -> Bool>> = actionKey("SetProgress")
    public static let SetSelection: SemanticsPropertyKey<AccessibilityAction<(Int, Int, Bool) -> Bool>> = actionKey("SetSelection")
    public static let SetText: SemanticsPropertyKey<AccessibilityAction<(String) -> Bool>> = actionKey("SetText")
    public static let SetTextSubstitution: SemanticsPropertyKey<AccessibilityAction<(AnnotatedString) -> Bool>> = actionKey("SetTextSubstitution")
    public static let ShowTextSubstitution: SemanticsPropertyKey<AccessibilityAction<(Bool) -> Bool>> = actionKey("ShowTextSubstitution")
    public static let ClearTextSubstitution: SemanticsPropertyKey<AccessibilityAction<() -> Bool>> = actionKey("ClearTextSubstitution")
    public static let InsertTextAtCursor: SemanticsPropertyKey<AccessibilityAction<(String) -> Bool>> = actionKey("InsertTextAtCursor")
    public static let OnImeAction: SemanticsPropertyKey<AccessibilityAction<() -> Bool>> = actionKey("PerformImeAction")
    public static let CopyText: SemanticsPropertyKey<AccessibilityAction<() -> Bool>> = actionKey("CopyText")
    public static let CutText: SemanticsPropertyKey<AccessibilityAction<() -> Bool>> = actionKey("CutText")
    public static let PasteText: SemanticsPropertyKey<AccessibilityAction<() -> Bool>> = actionKey("PasteText")
    public static let Expand: SemanticsPropertyKey<AccessibilityAction<() -> Bool>> = actionKey("Expand")
    public static let Collapse: SemanticsPropertyKey<AccessibilityAction<() -> Bool>> = actionKey("Collapse")
    public static let Dismiss: SemanticsPropertyKey<AccessibilityAction<() -> Bool>> = actionKey("Dismiss")
    public static let RequestFocus: SemanticsPropertyKey<AccessibilityAction<() -> Bool>> = actionKey("RequestFocus")
    public static let PageUp: SemanticsPropertyKey<AccessibilityAction<() -> Bool>> = actionKey("PageUp")
    public static let PageLeft: SemanticsPropertyKey<AccessibilityAction<() -> Bool>> = actionKey("PageLeft")
    public static let PageDown: SemanticsPropertyKey<AccessibilityAction<() -> Bool>> = actionKey("PageDown")
    public static let PageRight: SemanticsPropertyKey<AccessibilityAction<() -> Bool>> = actionKey("PageRight")
    public static let GetScrollViewportLength: SemanticsPropertyKey<AccessibilityAction<(inout [Float]) -> Bool>> = actionKey("GetScrollViewportLength")
    public static let ScrollByOffset = SemanticsPropertyKey<(CGPoint) async -> CGPoint>(name: "ScrollByOffset")
    public static let CustomActions: SemanticsPropertyKey<[CustomAccessibilityAction]> = accessibilityKey("CustomActions") { p, c in (p ?? []) + c }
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

/// Properties only this translation has.
enum LocalSemanticsProperties {
    /// UIAccessibility's hint, read after a pause (`Modifier.help`).
    static let UIHint: SemanticsPropertyKey<String> = accessibilityKey("UIHint")
    static let TextPlaceholder: SemanticsPropertyKey<String> = SemanticsPropertyKey(name: "TextPlaceholder")
    static let IsSearchField: SemanticsPropertyKey<Bool> = SemanticsPropertyKey(name: "IsSearchField")
    static let IsMultilineText: SemanticsPropertyKey<Bool> = SemanticsPropertyKey(name: "IsMultilineText")
    static let LargeContent: SemanticsPropertyKey<LargeContentValue> = SemanticsPropertyKey(name: "LargeContent")
    static let ScrollMirrored: SemanticsPropertyKey<Bool> = SemanticsPropertyKey(name: "ScrollMirrored")
}
typealias LargeContentValue = LargeContent

public extension SemanticsConfiguration {
    var contentDescription: String? {
        get { getOrNull(SemanticsProperties.ContentDescription)?.joined(separator: ", ") }
        set { update(SemanticsProperties.ContentDescription, newValue.map { [$0] }) }
    }
    var text: [String] {
        get { getOrNull(SemanticsProperties.Text)?.map(\.text) ?? [] }
        set { update(SemanticsProperties.Text, newValue.isEmpty ? nil : newValue.map { AnnotatedString($0) }) }
    }
    var editableText: String? {
        get { getOrNull(SemanticsProperties.EditableText)?.text }
        set { update(SemanticsProperties.EditableText, newValue.map { AnnotatedString($0) }) }
    }
    var traversalIndex: Float {
        get { getOrNull(SemanticsProperties.TraversalIndex) ?? 0 }
        set { set(SemanticsProperties.TraversalIndex, newValue) }
    }
    var isHiddenFromAccessibility: Bool {
        get { contains(SemanticsProperties.HideFromAccessibility) || contains(SemanticsProperties.InvisibleToUser) }
        set { update(SemanticsProperties.HideFromAccessibility, newValue ? () : nil) }
    }
    var stateDescription: String? { get { getOrNull(SemanticsProperties.StateDescription) } set { update(SemanticsProperties.StateDescription, newValue) } }
    var role: Role? { get { getOrNull(SemanticsProperties.Role) } set { update(SemanticsProperties.Role, newValue) } }
    var selected: Bool? { get { getOrNull(SemanticsProperties.Selected) } set { update(SemanticsProperties.Selected, newValue) } }
    var toggleableState: ToggleableState? { get { getOrNull(SemanticsProperties.ToggleableState) } set { update(SemanticsProperties.ToggleableState, newValue) } }
    var progressBarRangeInfo: ProgressBarRangeInfo? { get { getOrNull(SemanticsProperties.ProgressBarRangeInfo) } set { update(SemanticsProperties.ProgressBarRangeInfo, newValue) } }
    var textSelectionRange: TextRange? { get { getOrNull(SemanticsProperties.TextSelectionRange) } set { update(SemanticsProperties.TextSelectionRange, newValue) } }
    var paneTitle: String? { get { getOrNull(SemanticsProperties.PaneTitle) } set { update(SemanticsProperties.PaneTitle, newValue) } }
    var liveRegion: LiveRegionMode? { get { getOrNull(SemanticsProperties.LiveRegion) } set { update(SemanticsProperties.LiveRegion, newValue) } }
    var testTag: String? { get { getOrNull(SemanticsProperties.TestTag) } set { update(SemanticsProperties.TestTag, newValue) } }
    var focused: Bool? { get { getOrNull(SemanticsProperties.Focused) } set { update(SemanticsProperties.Focused, newValue) } }
    var collectionInfo: CollectionInfo? { get { getOrNull(SemanticsProperties.CollectionInfo) } set { update(SemanticsProperties.CollectionInfo, newValue) } }
    var collectionItemInfo: CollectionItemInfo? { get { getOrNull(SemanticsProperties.CollectionItemInfo) } set { update(SemanticsProperties.CollectionItemInfo, newValue) } }
    var hintText: String? { get { getOrNull(SemanticsProperties.HintText) } set { update(SemanticsProperties.HintText, newValue) } }
    var contentType: ContentType? { get { getOrNull(SemanticsProperties.ContentType) } set { update(SemanticsProperties.ContentType, newValue) } }
    var contentDataType: ContentDataType? { get { getOrNull(SemanticsProperties.ContentDataType) } set { update(SemanticsProperties.ContentDataType, newValue) } }
    var inputTextSuggestionState: InputTextSuggestionState? { get { getOrNull(SemanticsProperties.InputTextSuggestionState) } set { update(SemanticsProperties.InputTextSuggestionState, newValue) } }
    var horizontalScrollAxisRange: ScrollAxisRange? { get { getOrNull(SemanticsProperties.HorizontalScrollAxisRange) } set { update(SemanticsProperties.HorizontalScrollAxisRange, newValue) } }
    var verticalScrollAxisRange: ScrollAxisRange? { get { getOrNull(SemanticsProperties.VerticalScrollAxisRange) } set { update(SemanticsProperties.VerticalScrollAxisRange, newValue) } }
    var textSubstitution: AnnotatedString? { get { getOrNull(SemanticsProperties.TextSubstitution) } set { update(SemanticsProperties.TextSubstitution, newValue) } }
    var isShowingTextSubstitution: Bool? { get { getOrNull(SemanticsProperties.IsShowingTextSubstitution) } set { update(SemanticsProperties.IsShowingTextSubstitution, newValue) } }
    var inputText: AnnotatedString? { get { getOrNull(SemanticsProperties.InputText) } set { update(SemanticsProperties.InputText, newValue) } }
    var imeAction: ImeAction? { get { getOrNull(SemanticsProperties.ImeAction) } set { update(SemanticsProperties.ImeAction, newValue) } }
    var isEditable: Bool? { get { getOrNull(SemanticsProperties.IsEditable) } set { update(SemanticsProperties.IsEditable, newValue) } }
    var maxTextLength: Int? { get { getOrNull(SemanticsProperties.MaxTextLength) } set { update(SemanticsProperties.MaxTextLength, newValue) } }
    var backgroundColor: ColorProducer? { get { getOrNull(SemanticsProperties.BackgroundColor) } set { update(SemanticsProperties.BackgroundColor, newValue) } }
    var shape: Shape? { get { getOrNull(SemanticsProperties.Shape) } set { update(SemanticsProperties.Shape, newValue) } }
    var textCompositionRange: TextRange? {
        get { getOrNull(SemanticsProperties.TextCompositionRange) ?? nil }
        set { set(SemanticsProperties.TextCompositionRange, newValue) }
    }
    var isHeading: Bool { get { contains(SemanticsProperties.Heading) } set { update(SemanticsProperties.Heading, newValue ? () : nil) } }
    var isDisabled: Bool { get { contains(SemanticsProperties.Disabled) } set { update(SemanticsProperties.Disabled, newValue ? () : nil) } }
    var isPassword: Bool { get { contains(SemanticsProperties.Password) } set { update(SemanticsProperties.Password, newValue ? () : nil) } }
    var isSelectableGroup: Bool { get { contains(SemanticsProperties.SelectableGroup) } set { update(SemanticsProperties.SelectableGroup, newValue ? () : nil) } }
    var isTraversalGroup: Bool { get { getOrNull(SemanticsProperties.IsTraversalGroup) ?? false } set { update(SemanticsProperties.IsTraversalGroup, newValue ? true : nil) } }
    var isContainer: Bool { get { getOrNull(SemanticsProperties.IsContainer) ?? false } set { update(SemanticsProperties.IsContainer, newValue ? true : nil) } }
    var isSensitiveData: Bool { get { getOrNull(SemanticsProperties.IsSensitiveData) ?? false } set { update(SemanticsProperties.IsSensitiveData, newValue ? true : nil) } }
    var isPasswordObfuscated: Bool { get { getOrNull(SemanticsProperties.IsPasswordObfuscated) ?? isPassword } set { set(SemanticsProperties.IsPasswordObfuscated, newValue) } }
    var textPlaceholder: String? { get { getOrNull(LocalSemanticsProperties.TextPlaceholder) } set { update(LocalSemanticsProperties.TextPlaceholder, newValue) } }
    var isSearchField: Bool { get { getOrNull(LocalSemanticsProperties.IsSearchField) ?? false } set { update(LocalSemanticsProperties.IsSearchField, newValue ? true : nil) } }
    var isMultilineText: Bool { get { getOrNull(LocalSemanticsProperties.IsMultilineText) ?? false } set { update(LocalSemanticsProperties.IsMultilineText, newValue ? true : nil) } }
    /// iOS Large Content Viewer (`showsLargeContentViewer`): shown on long press at accessibility text sizes.
    var largeContent: LargeContent? { get { getOrNull(LocalSemanticsProperties.LargeContent) } set { update(LocalSemanticsProperties.LargeContent, newValue) } }
    /// The index of the item with this key in a lazy layout, -1 when there is none.
    var indexForKey: ((AnyHashable) -> Int)? { get { getOrNull(SemanticsProperties.IndexForKey) } set { update(SemanticsProperties.IndexForKey, newValue) } }
    var customActions: [CustomAccessibilityAction] {
        get { getOrNull(SemanticsActions.CustomActions) ?? [] }
        set { update(SemanticsActions.CustomActions, newValue.isEmpty ? nil : newValue) }
    }

    // Compose's receiver functions.
    func heading() { isHeading = true }
    func textEntryKey() { set(SemanticsProperties.TextEntryKey, ()) }
    func disabled() { isDisabled = true }
    func password(isPasswordObfuscated obfuscated: Bool = true) { isPassword = true; isPasswordObfuscated = obfuscated }
    func hideFromAccessibility() { isHiddenFromAccessibility = true }
    func invisibleToUser() { set(SemanticsProperties.InvisibleToUser, ()) }
    func popup() { set(SemanticsProperties.IsPopup, ()) }
    func dialog() { set(SemanticsProperties.IsDialog, ()) }
    func selectableGroup() { isSelectableGroup = true }
    func error(_ description: String) { set(SemanticsProperties.Error, description) }
    func indexForKey(_ mapping: @escaping (AnyHashable) -> Int) { set(SemanticsProperties.IndexForKey, mapping) }
    /// The message of an error.
    var error: String? { get { getOrNull(SemanticsProperties.Error) } set { update(SemanticsProperties.Error, newValue) } }

    func getTextLayoutResult(label: String? = nil, action: ((inout [TextLayoutResult]) -> Bool)?) { set(SemanticsActions.GetTextLayoutResult, AccessibilityAction(label: label, action: action)) }
    func scrollByOffset(_ action: @escaping (CGPoint) async -> CGPoint) { set(SemanticsActions.ScrollByOffset, action) }
    func onImeAction(_ imeActionType: ImeAction, label: String? = nil, action: (() -> Bool)?) {
        imeAction = imeActionType
        onImeAction(label: label, action: action)
    }
    func getScrollViewportLength(label: String? = nil, action: @escaping () -> Float?) {
        set(SemanticsActions.GetScrollViewportLength, AccessibilityAction(label: label, action: { out in
            guard let viewport = action() else { return false }
            out.append(viewport)
            return true
        }))
    }
    var onClick: AccessibilityAction<() -> Bool>? { get { getOrNull(SemanticsActions.OnClick) } set { update(SemanticsActions.OnClick, newValue) } }
    func onClick(label: String? = nil, action: (() -> Bool)?) { set(SemanticsActions.OnClick, AccessibilityAction(label: label, action: action)) }
    var onLongClick: AccessibilityAction<() -> Bool>? { get { getOrNull(SemanticsActions.OnLongClick) } set { update(SemanticsActions.OnLongClick, newValue) } }
    func onLongClick(label: String? = nil, action: (() -> Bool)?) { set(SemanticsActions.OnLongClick, AccessibilityAction(label: label, action: action)) }
    var scrollBy: AccessibilityAction<(CGFloat, CGFloat) -> Bool>? { get { getOrNull(SemanticsActions.ScrollBy) } set { update(SemanticsActions.ScrollBy, newValue) } }
    func scrollBy(label: String? = nil, action: ((CGFloat, CGFloat) -> Bool)?) { set(SemanticsActions.ScrollBy, AccessibilityAction(label: label, action: action)) }
    var scrollToIndex: AccessibilityAction<(Int) -> Bool>? { get { getOrNull(SemanticsActions.ScrollToIndex) } set { update(SemanticsActions.ScrollToIndex, newValue) } }
    func scrollToIndex(label: String? = nil, action: ((Int) -> Bool)?) { set(SemanticsActions.ScrollToIndex, AccessibilityAction(label: label, action: action)) }
    var setProgress: AccessibilityAction<(Float) -> Bool>? { get { getOrNull(SemanticsActions.SetProgress) } set { update(SemanticsActions.SetProgress, newValue) } }
    func setProgress(label: String? = nil, action: ((Float) -> Bool)?) { set(SemanticsActions.SetProgress, AccessibilityAction(label: label, action: action)) }
    var dismiss: AccessibilityAction<() -> Bool>? { get { getOrNull(SemanticsActions.Dismiss) } set { update(SemanticsActions.Dismiss, newValue) } }
    func dismiss(label: String? = nil, action: (() -> Bool)?) { set(SemanticsActions.Dismiss, AccessibilityAction(label: label, action: action)) }
    var expand: AccessibilityAction<() -> Bool>? { get { getOrNull(SemanticsActions.Expand) } set { update(SemanticsActions.Expand, newValue) } }
    func expand(label: String? = nil, action: (() -> Bool)?) { set(SemanticsActions.Expand, AccessibilityAction(label: label, action: action)) }
    var collapse: AccessibilityAction<() -> Bool>? { get { getOrNull(SemanticsActions.Collapse) } set { update(SemanticsActions.Collapse, newValue) } }
    func collapse(label: String? = nil, action: (() -> Bool)?) { set(SemanticsActions.Collapse, AccessibilityAction(label: label, action: action)) }
    var setText: AccessibilityAction<(String) -> Bool>? { get { getOrNull(SemanticsActions.SetText) } set { update(SemanticsActions.SetText, newValue) } }
    func setText(label: String? = nil, action: ((String) -> Bool)?) { set(SemanticsActions.SetText, AccessibilityAction(label: label, action: action)) }
    var insertTextAtCursor: AccessibilityAction<(String) -> Bool>? { get { getOrNull(SemanticsActions.InsertTextAtCursor) } set { update(SemanticsActions.InsertTextAtCursor, newValue) } }
    func insertTextAtCursor(label: String? = nil, action: ((String) -> Bool)?) { set(SemanticsActions.InsertTextAtCursor, AccessibilityAction(label: label, action: action)) }
    var setSelection: AccessibilityAction<(Int, Int, Bool) -> Bool>? { get { getOrNull(SemanticsActions.SetSelection) } set { update(SemanticsActions.SetSelection, newValue) } }
    func setSelection(label: String? = nil, action: ((Int, Int, Bool) -> Bool)?) { set(SemanticsActions.SetSelection, AccessibilityAction(label: label, action: action)) }
    var requestFocus: AccessibilityAction<() -> Bool>? { get { getOrNull(SemanticsActions.RequestFocus) } set { update(SemanticsActions.RequestFocus, newValue) } }
    func requestFocus(label: String? = nil, action: (() -> Bool)?) { set(SemanticsActions.RequestFocus, AccessibilityAction(label: label, action: action)) }
    var onImeAction: AccessibilityAction<() -> Bool>? { get { getOrNull(SemanticsActions.OnImeAction) } set { update(SemanticsActions.OnImeAction, newValue) } }
    func onImeAction(label: String? = nil, action: (() -> Bool)?) { set(SemanticsActions.OnImeAction, AccessibilityAction(label: label, action: action)) }
    var copyText: AccessibilityAction<() -> Bool>? { get { getOrNull(SemanticsActions.CopyText) } set { update(SemanticsActions.CopyText, newValue) } }
    func copyText(label: String? = nil, action: (() -> Bool)?) { set(SemanticsActions.CopyText, AccessibilityAction(label: label, action: action)) }
    var cutText: AccessibilityAction<() -> Bool>? { get { getOrNull(SemanticsActions.CutText) } set { update(SemanticsActions.CutText, newValue) } }
    func cutText(label: String? = nil, action: (() -> Bool)?) { set(SemanticsActions.CutText, AccessibilityAction(label: label, action: action)) }
    var pasteText: AccessibilityAction<() -> Bool>? { get { getOrNull(SemanticsActions.PasteText) } set { update(SemanticsActions.PasteText, newValue) } }
    func pasteText(label: String? = nil, action: (() -> Bool)?) { set(SemanticsActions.PasteText, AccessibilityAction(label: label, action: action)) }
    var setTextSubstitution: AccessibilityAction<(AnnotatedString) -> Bool>? { get { getOrNull(SemanticsActions.SetTextSubstitution) } set { update(SemanticsActions.SetTextSubstitution, newValue) } }
    func setTextSubstitution(label: String? = nil, action: ((AnnotatedString) -> Bool)?) { set(SemanticsActions.SetTextSubstitution, AccessibilityAction(label: label, action: action)) }
    var showTextSubstitution: AccessibilityAction<(Bool) -> Bool>? { get { getOrNull(SemanticsActions.ShowTextSubstitution) } set { update(SemanticsActions.ShowTextSubstitution, newValue) } }
    func showTextSubstitution(label: String? = nil, action: ((Bool) -> Bool)?) { set(SemanticsActions.ShowTextSubstitution, AccessibilityAction(label: label, action: action)) }
    var clearTextSubstitution: AccessibilityAction<() -> Bool>? { get { getOrNull(SemanticsActions.ClearTextSubstitution) } set { update(SemanticsActions.ClearTextSubstitution, newValue) } }
    func clearTextSubstitution(label: String? = nil, action: (() -> Bool)?) { set(SemanticsActions.ClearTextSubstitution, AccessibilityAction(label: label, action: action)) }
    var pageUp: AccessibilityAction<() -> Bool>? { get { getOrNull(SemanticsActions.PageUp) } set { update(SemanticsActions.PageUp, newValue) } }
    func pageUp(label: String? = nil, action: (() -> Bool)?) { set(SemanticsActions.PageUp, AccessibilityAction(label: label, action: action)) }
    var pageDown: AccessibilityAction<() -> Bool>? { get { getOrNull(SemanticsActions.PageDown) } set { update(SemanticsActions.PageDown, newValue) } }
    func pageDown(label: String? = nil, action: (() -> Bool)?) { set(SemanticsActions.PageDown, AccessibilityAction(label: label, action: action)) }
    var pageLeft: AccessibilityAction<() -> Bool>? { get { getOrNull(SemanticsActions.PageLeft) } set { update(SemanticsActions.PageLeft, newValue) } }
    func pageLeft(label: String? = nil, action: (() -> Bool)?) { set(SemanticsActions.PageLeft, AccessibilityAction(label: label, action: action)) }
    var pageRight: AccessibilityAction<() -> Bool>? { get { getOrNull(SemanticsActions.PageRight) } set { update(SemanticsActions.PageRight, newValue) } }
    func pageRight(label: String? = nil, action: (() -> Bool)?) { set(SemanticsActions.PageRight, AccessibilityAction(label: label, action: action)) }
    var onFillData: AccessibilityAction<(FillableData) -> Bool>? { get { getOrNull(SemanticsActions.OnFillData) } set { update(SemanticsActions.OnFillData, newValue) } }
    func onFillData(label: String? = nil, action: ((FillableData) -> Bool)?) { set(SemanticsActions.OnFillData, AccessibilityAction(label: label, action: action)) }
    var onAutofillText: AccessibilityAction<(String) -> Bool>? { get { getOrNull(SemanticsActions.OnAutofillText) } set { update(SemanticsActions.OnAutofillText, newValue) } }
    func onAutofillText(label: String? = nil, action: ((String) -> Bool)?) { set(SemanticsActions.OnAutofillText, AccessibilityAction(label: label, action: action)) }
}

extension SemanticsConfiguration {
    package var hint: String? { get { getOrNull(LocalSemanticsProperties.UIHint) } set { update(LocalSemanticsProperties.UIHint, newValue) } }
    /// The container starts at the bottom or the right (ScrollAxisRange.reverseScrolling, or right to left).
    var scrollMirrored: Bool? { get { getOrNull(LocalSemanticsProperties.ScrollMirrored) } set { update(LocalSemanticsProperties.ScrollMirrored, newValue) } }
    /// Scrolls the way the screen counts: down and to the right.
    func scrollOnScreen(_ dx: CGFloat, _ dy: CGFloat) -> Bool {
        let sign: CGFloat = scrollMirrored == true ? -1 : 1
        return scrollBy?.action?(sign * dx, sign * dy) ?? false
    }

    /// What VoiceOver makes an element of. A test tag counts: UI tests find elements by it.
    var isEmptyForAccessibility: Bool {
        contentDescription == nil && text.isEmpty && stateDescription == nil && role == nil && !isHeading
            && selected == nil && toggleableState == nil && progressBarRangeInfo == nil && editableText == nil
            && paneTitle == nil && onClick == nil && onLongClick == nil && setProgress == nil && customActions.isEmpty
            && dismiss == nil && expand == nil && collapse == nil && setText == nil && scrollBy == nil
            && collectionInfo == nil && testTag == nil
    }
}
#endif
