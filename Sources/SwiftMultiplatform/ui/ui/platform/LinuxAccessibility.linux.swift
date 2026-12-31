// SPDX-License-Identifier: Apache-2.0
// The window's semantics for the desktop's screen reader (Orca) over AT-SPI2, through AccessKit's C API. It is here when
// pkg-config's folders have accesskit.pc (Tools/get-accesskit.sh); without it the second class below does nothing.
#if os(Linux) && canImport(SwiftMultiplatformSkia)
import SwiftMultiplatformFoundation
import SwiftMultiplatformSkia
import Dispatch

#if canImport(CAccessKit)
import CAccessKit

/// What AccessKit says on a thread of its own, kept for the window's loop. It lives as long as the program: AccessKit may
/// still call after its adapter is freed.
private final class AccessibilityInbox: @unchecked Sendable {
    private let queue = DispatchQueue(label: "compose.accessibility")
    private var active = false, activated = false
    private var requests: [AccessibleRequest] = []

    func activate() { queue.sync { active = true; activated = true } }
    func deactivate() { queue.sync { active = false; requests = [] } }
    func add(_ r: AccessibleRequest) { queue.sync { requests.append(r) } }
    var isActive: Bool { queue.sync { active } }
    /// True once after a screen reader turned up: it needs the whole tree.
    func takeActivated() -> Bool { queue.sync { defer { activated = false }; return activated } }
    func takeRequests() -> [AccessibleRequest] { queue.sync { defer { requests = [] }; return requests } }
}

private func accessKitActivated(_ userdata: UnsafeMutableRawPointer?) -> OpaquePointer? {
    Unmanaged<AccessibilityInbox>.fromOpaque(userdata!).takeUnretainedValue().activate()
    cw_wake()
    return nil      // the tree follows from the window's loop
}

private func accessKitDeactivated(_ userdata: UnsafeMutableRawPointer?) {
    Unmanaged<AccessibilityInbox>.fromOpaque(userdata!).takeUnretainedValue().deactivate()
}

private func accessKitAsked(_ request: UnsafeMutablePointer<accesskit_action_request>?, _ userdata: UnsafeMutableRawPointer?) {
    guard let request else { return }
    defer { accesskit_action_request_free(request) }
    guard let r = accessibleRequest(request) else { return }
    Unmanaged<AccessibilityInbox>.fromOpaque(userdata!).takeUnretainedValue().add(r)
    cw_wake()
}

private func accessibleRequest(_ request: UnsafeMutablePointer<accesskit_action_request>) -> AccessibleRequest? {
    let action: AccessibleAction
    switch cak_request_action(request) {
    case CAK_ACTION_CLICK: action = .click
    case CAK_ACTION_FOCUS: action = .focus
    case CAK_ACTION_SET_VALUE: action = .setValue
    case CAK_ACTION_SET_TEXT_SELECTION: action = .setTextSelection
    case CAK_ACTION_SCROLL_INTO_VIEW: action = .scrollIntoView
    case CAK_ACTION_SCROLL_UP: action = .scrollUp
    case CAK_ACTION_SCROLL_DOWN: action = .scrollDown
    case CAK_ACTION_SCROLL_LEFT: action = .scrollLeft
    case CAK_ACTION_SCROLL_RIGHT: action = .scrollRight
    default: return nil
    }
    var out = AccessibleRequest(action: action, target: cak_request_target(request))
    out.text = cak_request_text(request).map { String(cString: $0) }
    var number = 0.0
    if cak_request_number(request, &number) { out.number = number }
    var anchor: UInt64 = 0, focus: UInt64 = 0, anchorIndex = 0, focusIndex = 0
    if cak_request_selection(request, &anchor, &anchorIndex, &focus, &focusIndex) {
        out.selection = AccessibleSelection(anchor: AccessiblePosition(run: anchor, index: Int(anchorIndex)), focus: AccessiblePosition(run: focus, index: Int(focusIndex)))
    }
    return out
}

/// The tree on its way to AccessKit, which asks for it while `update_if_active` runs.
private final class AccessibilityUpdate {
    let tree: AccessibleTree
    init(_ tree: AccessibleTree) { self.tree = tree }
}

private func accessKitUpdate(_ userdata: UnsafeMutableRawPointer?) -> OpaquePointer? {
    let tree = Unmanaged<AccessibilityUpdate>.fromOpaque(userdata!).takeUnretainedValue().tree
    let update = accesskit_tree_update_with_capacity_and_focus(numericCast(tree.nodes.count), tree.focus)
    let info = accesskit_tree_info_new(AccessibilityTreeBuilder.windowId)
    accesskit_tree_info_set_toolkit_name(info, "SwiftMultiplatform")
    accesskit_tree_update_set_tree_info(update, info)
    for node in tree.nodes { accesskit_tree_update_push_node(update, node.id, accessKitNode(node)) }
    return update
}

private func accessKitRole(_ role: AccessibleRole) -> UInt8 {
    switch role {
    case .window: CAK_ROLE_WINDOW
    case .generic: CAK_ROLE_GENERIC_CONTAINER
    case .group: CAK_ROLE_GROUP
    case .label: CAK_ROLE_LABEL
    case .image: CAK_ROLE_IMAGE
    case .heading: CAK_ROLE_HEADING
    case .link: CAK_ROLE_LINK
    case .button: CAK_ROLE_BUTTON
    case .checkBox: CAK_ROLE_CHECK_BOX
    case .switchControl: CAK_ROLE_SWITCH
    case .radioButton: CAK_ROLE_RADIO_BUTTON
    case .radioGroup: CAK_ROLE_RADIO_GROUP
    case .tab: CAK_ROLE_TAB
    case .tabList: CAK_ROLE_TAB_LIST
    case .comboBox: CAK_ROLE_COMBO_BOX
    case .spinButton: CAK_ROLE_SPIN_BUTTON
    case .slider: CAK_ROLE_SLIDER
    case .progressIndicator: CAK_ROLE_PROGRESS_INDICATOR
    case .textInput: CAK_ROLE_TEXT_INPUT
    case .multilineTextInput: CAK_ROLE_MULTILINE_TEXT_INPUT
    case .passwordInput: CAK_ROLE_PASSWORD_INPUT
    case .searchInput: CAK_ROLE_SEARCH_INPUT
    case .textRun: CAK_ROLE_TEXT_RUN
    case .list: CAK_ROLE_LIST
    case .listItem: CAK_ROLE_LIST_ITEM
    case .grid: CAK_ROLE_GRID
    case .dialog: CAK_ROLE_DIALOG
    }
}

private func accessKitAction(_ action: AccessibleAction) -> UInt8 {
    switch action {
    case .click: CAK_ACTION_CLICK
    case .focus: CAK_ACTION_FOCUS
    case .setValue: CAK_ACTION_SET_VALUE
    case .setTextSelection: CAK_ACTION_SET_TEXT_SELECTION
    case .scrollIntoView: CAK_ACTION_SCROLL_INTO_VIEW
    case .scrollUp: CAK_ACTION_SCROLL_UP
    case .scrollDown: CAK_ACTION_SCROLL_DOWN
    case .scrollLeft: CAK_ACTION_SCROLL_LEFT
    case .scrollRight: CAK_ACTION_SCROLL_RIGHT
    }
}

/// The tree update takes the node over.
private func accessKitNode(_ n: AccessibleNode) -> OpaquePointer? {
    let out = cak_node_new(accessKitRole(n.role))
    if let v = n.label { accesskit_node_set_label(out, v) }
    if let v = n.value { accesskit_node_set_value(out, v) }
    if let v = n.description { accesskit_node_set_description(out, v) }
    if let v = n.placeholder { accesskit_node_set_placeholder(out, v) }
    accesskit_node_set_bounds(out, accesskit_rect(x0: Double(n.bounds.minX), y0: Double(n.bounds.minY), x1: Double(n.bounds.maxX), y1: Double(n.bounds.maxY)))
    if !n.children.isEmpty { accesskit_node_set_children(out, numericCast(n.children.count), n.children) }
    for action in n.actions { cak_node_add_action(out, accessKitAction(action)) }
    if n.isDisabled { accesskit_node_set_disabled(out) }
    if n.isReadOnly { accesskit_node_set_read_only(out) }
    if n.isModal { accesskit_node_set_modal(out) }
    if let t = n.toggled { cak_node_set_toggled(out, t == .off ? 0 : t == .on ? 1 : 2) }
    if let v = n.selected { accesskit_node_set_selected(out, v) }
    if let r = n.range {
        accesskit_node_set_numeric_value(out, r.value)
        accesskit_node_set_min_numeric_value(out, r.min)
        accesskit_node_set_max_numeric_value(out, r.max)
        accesskit_node_set_numeric_value_step(out, r.step)
    }
    if let v = n.live { cak_node_set_live(out, v == .assertive) }
    if let v = n.level { accesskit_node_set_level(out, numericCast(v)) }
    if let v = n.position { accesskit_node_set_position_in_set(out, numericCast(v)) }
    if let v = n.setSize { accesskit_node_set_size_of_set(out, numericCast(v)) }
    if let v = n.rowCount { accesskit_node_set_row_count(out, numericCast(v)) }
    if let v = n.columnCount { accesskit_node_set_column_count(out, numericCast(v)) }
    if let v = n.rowIndex { accesskit_node_set_row_index(out, numericCast(v)) }
    if let v = n.columnIndex { accesskit_node_set_column_index(out, numericCast(v)) }
    if n.role == .textRun {
        if !n.characterLengths.isEmpty { accesskit_node_set_character_lengths(out, numericCast(n.characterLengths.count), n.characterLengths) }
        if !n.wordStarts.isEmpty { accesskit_node_set_word_starts(out, numericCast(n.wordStarts.count), n.wordStarts) }
    }
    if let v = n.previousOnLine { accesskit_node_set_previous_on_line(out, v) }
    if let v = n.nextOnLine { accesskit_node_set_next_on_line(out, v) }
    if let s = n.selection { cak_node_set_text_selection(out, s.anchor.run, numericCast(s.anchor.index), s.focus.run, numericCast(s.focus.index)) }
    return out
}

@MainActor
final class LinuxAccessibility {
    private let view: ComposeView
    private let title: String
    private let inbox = AccessibilityInbox()
    private var adapter: OpaquePointer?
    /// What the screen reader was last told of.
    private var seen: Int32?
    /// Milliseconds, as the window's loop counts.
    private var toldAt = 0.0
    /// Compose tells Android's services at most every 100 ms.
    private static let interval = 100.0

    init(view: ComposeView, title: String) {
        self.view = view
        self.title = title
        let userdata = Unmanaged.passRetained(inbox).toOpaque()
        adapter = accesskit_unix_adapter_new(accessKitActivated, userdata, accessKitAsked, userdata, accessKitDeactivated, userdata)
    }

    private func build() -> (AccessibilityTreeBuilder, AccessibleTree) {
        let builder = AccessibilityTreeBuilder(scale: view.scale)
        let size = CGSize(width: view.bounds.width * view.scale, height: view.bounds.height * view.scale)
        return (builder, builder.build(title: title, size: size, windows: view.accessibilityWindows()))
    }

    private var isDue: Bool { inbox.isActive && seen != view.contentVersion }

    /// Milliseconds until a change may be told, nil with nothing to tell.
    func wait(_ now: Double) -> Double? { isDue ? max(0, toldAt + Self.interval - now) : nil }

    /// Called by the window's loop after each frame.
    func update(_ now: Double) {
        if inbox.takeActivated() { seen = nil; toldAt = 0 }
        guard let adapter, isDue, now >= toldAt + Self.interval else { return }
        seen = view.contentVersion
        toldAt = now
        let update = AccessibilityUpdate(build().1)
        accesskit_unix_adapter_update_if_active(adapter, accessKitUpdate, Unmanaged.passUnretained(update).toOpaque())
        withExtendedLifetime(update) {}
    }

    /// Runs what the screen reader asked for. True when there was anything.
    func handleRequests() -> Bool {
        let requests = inbox.takeRequests()
        for r in requests {
            view.measureAndLayout()
            // A tree of this moment: the last one's lambdas may be old.
            let (builder, _) = build()
            builder.perform(r)
        }
        return !requests.isEmpty
    }

    func focus(_ on: Bool) { if let adapter { accesskit_unix_adapter_update_window_focus_state(adapter, on) } }
    func close() {
        if let adapter { accesskit_unix_adapter_free(adapter) }
        adapter = nil
    }
}

#else

/// Built without AccessKit.
@MainActor
final class LinuxAccessibility {
    init(view: ComposeView, title: String) {}
    func wait(_ now: Double) -> Double? { nil }
    func update(_ now: Double) {}
    func handleRequests() -> Bool { false }
    func focus(_ on: Bool) {}
    func close() {}
}
#endif
#endif
