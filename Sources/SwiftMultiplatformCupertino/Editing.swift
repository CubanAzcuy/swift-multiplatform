#if canImport(UIKit)
import UIKit
import PhotosUI
import UniformTypeIdentifiers
import SwiftMultiplatform

// Edit mode (UITableView editing: delete circles, reorder handles with lift, multi-select) and the native
// pickers (PhotosPicker, fileImporter).

/// SwiftUI's `EditMode` environment: `LocalEditMode.current` is the binding a list reads.
public let LocalEditMode = compositionLocalOf { Binding<Bool>.constant(false) }

/// SwiftUI's `ForEach(items) { }.onDelete { }.onMove { }` inside a `Section`, with UITableView's editing
/// UI. While `LocalEditMode` is on, each row shows a red minus circle (tap: a trailing Delete button
/// slides in), a reorder grip (drag: the row lifts 1.03× with a shadow, the others make room with the
/// view spring) and, with `selection`, a check circle. Outside edit mode rows swipe to delete.
public func EditableForEach<T, ID: Hashable>(_ items: some BindingConvertible<[T]>, id: @escaping (T) -> ID,
                                             selection: Binding<Set<ID>>? = nil,
                                             onDelete: Bool = true, onMove: Bool = true,
                                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                             row: @escaping (T) -> Void) {
    let b = items.binding
    let editing = LocalEditMode.current.wrappedValue
    let drag = remember(file: file, line: line, column: column) { DragOrder<ID>() }
    let list = b.wrappedValue
    for (index, item) in list.enumerated() {
        let rowKey = id(item)
        key(AnyHashable(rowKey)) {
            EditableRow(index: index, count: list.count, key: rowKey, editing: editing, drag: drag, selection: selection,
                        canDelete: onDelete, canMove: onMove,
                        delete: { b.wrappedValue = b.value.filter { id($0) != rowKey } },
                        move: { from, to in
                            var v = b.value
                            let x = v.remove(at: from)
                            v.insert(x, at: max(0, min(v.count, to)))
                            b.wrappedValue = v
                        }) { row(item) }
        }
    }
}

/// Shared drag state for one EditableForEach: the dragged row, its offset and the uniform row height.
final class DragOrder<ID: Hashable> {
    let dragging = mutableStateOf(Optional<ID>.none)
    let fromIndex = mutableStateOf(0)
    let offset = mutableStateOf(CGFloat(0))
    var rowHeight: CGFloat = 53
    /// Index the dragged row would drop at.
    var target: Int { fromIndex.value + Int((offset.value / max(1, rowHeight)).rounded()) }
    /// For composition: the rows run again when the index changes, not at every move.
    lazy var targetState = derivedStateOf { [unowned self] in target }
}

func EditableRow<ID: Hashable>(index: Int, count: Int, key: ID, editing: Bool, drag: DragOrder<ID>,
                               selection: Binding<Set<ID>>?, canDelete: Bool, canMove: Bool,
                               delete: @escaping () -> Void, move: @escaping (Int, Int) -> Void,
                               content: @escaping () -> Void) {
    let colors = LocalColorScheme.current
    let confirming = remember { mutableStateOf(false) }
    if !editing && confirming.value { confirming.value = false }
    let isDragged = drag.dragging.value == key
    // Rows between the drag origin and target make room (animated with the UIView spring).
    let shift: CGFloat = {
        guard let d = drag.dragging.value, d != key else { return 0 }
        let from = drag.fromIndex.value, to = max(0, min(count - 1, drag.targetState.value))
        if from < to, index > from, index <= to { return -drag.rowHeight }
        if from > to, index < from, index >= to { return drag.rowHeight }
        return 0
    }()
    // At the drop the list takes its new order: what made room is in its place at once.
    let animatedShift = animateValueAsState(Float(shift), converter: .float, animationSpec: drag.dragging.value == nil ? .snap() : CupertinoMotion.viewSpring)
    let lift = animateValueAsState(Float(isDragged ? 1 : 0), converter: .float, animationSpec: CupertinoMotion.viewSpring)
    let edit = animateValueAsState(Float(editing ? 1 : 0), converter: .float, animationSpec: CupertinoMotion.viewSpring)
    let selected = selection?.wrappedValue.contains(key) ?? false

    let body = {
        Row(Modifier.fillMaxWidth(), verticalAlignment: .center) {
            // Leading control slides in with edit mode (UITableView indents content by 38 pt).
            Box(Modifier.layout { m, c in
                let w = 38 * CGFloat(edit.value)
                let p = m.measure(Constraints(minW: 0, maxW: 38, minH: 0, maxH: c.maxH))
                return layout(w, p.height) { _ in p.placeRelative(x: w - 38, y: 0) }
            }.clipToBounds()) {
                if let selection {
                    Box(Modifier.size(38, 44).clickable(interactionSource: nil, indication: nil, role: .checkbox) {
                        var s = selection.value
                        if s.contains(key) { s.remove(key) } else { s.insert(key) }
                        selection.wrappedValue = s
                        CupertinoHaptics.selection()
                    }.semantics { $0.contentDescription = selected ? "Deselect" : "Select"; $0.selected = selected },
                        contentAlignment: .centerStart) {
                        Icon(systemName: selected ? "checkmark.circle.fill" : "circle", contentDescription: nil, pointSize: 22,
                             tint: selected ? currentTint : colors.gray3)
                    }
                } else if canDelete {
                    Box(Modifier.size(38, 44).clickable(interactionSource: nil, indication: nil, role: .button) { confirming.value.toggle() }
                            .semantics { $0.contentDescription = "Delete" }, contentAlignment: .centerStart) {
                        Icon(systemName: "minus.circle.fill", contentDescription: nil, pointSize: 22, tint: colors.red)
                    }
                }
            }
            Box(Modifier.weight(1)) { content() }
            if editing && canMove && selection == nil {
                Box(Modifier.size(44, 44)
                        .semantics { $0.contentDescription = "Reorder" }
                        .pointerInput(index, count) { s in
                            try await s.detectDragGestures(onDragStart: { _ in
                                drag.fromIndex.value = index
                                drag.offset.value = 0
                                drag.dragging.value = key
                                CupertinoHaptics.impact(.light)
                            }, onDragEnd: {
                                let to = max(0, min(count - 1, drag.target))
                                drag.dragging.value = nil
                                drag.offset.value = 0
                                if to != index { move(index, to) }
                            }, onDragCancel: {
                                drag.dragging.value = nil
                                drag.offset.value = 0
                            }) { change, d in
                                change.consume()
                                let before = drag.target
                                let lo = -CGFloat(index) * drag.rowHeight, hi = CGFloat(count - 1 - index) * drag.rowHeight
                                drag.offset.value = max(lo, min(hi, drag.offset.value + d.y))
                                if drag.target != before { CupertinoHaptics.selection() }
                            }
                        }, contentAlignment: .center) {
                    Icon(systemName: "line.3.horizontal", contentDescription: nil, pointSize: 17, tint: colors.gray3)
                }
            }
            if confirming.value {
                Box(Modifier.fillMaxHeight().heightIn(min: 44).background(colors.red).clickable(role: .button) {
                    confirming.value = false
                    delete()
                }.padding(horizontal: 16).semantics { $0.contentDescription = "Confirm Delete" }, contentAlignment: .center) {
                    Text("Delete", color: Color(1, 1, 1))
                }
            }
        }
    }
    // Full-bleed like ListRow/SwipeActionsRow: the Section must not pad it again, and the measured height is
    // the real row pitch the reorder math needs.
    let rowModifier = Modifier.layoutId(ListRowInfo(fullBleed: true)).onSizeChanged { drag.rowHeight = max(1, $0.height) }
        .zIndex(isDragged ? 1 : 0).graphicsLayer {
        let l = CGFloat(lift.value)
        $0.translationY = isDragged ? drag.offset.value : CGFloat(animatedShift.value)
        $0.scaleX = 1 + 0.03 * l; $0.scaleY = 1 + 0.03 * l
        $0.shadowElevation = 12 * l
    }
    // One place for the content in and out of edit mode: what it remembers stays.
    SwipeActionsRow(trailing: editing || !canDelete ? [] : [SwipeAction("Delete", role: .destructive, action: delete)],
                    modifier: rowModifier, content: body)
}

// MARK: - Native pickers

#if !os(tvOS)
/// SwiftUI's `PhotosPicker(selection:maxSelectionCount:matching:)`: presents PHPickerViewController and
/// delivers the picked images (loaded as UIImage) to `onPick`.
public func PhotosPicker(_ title: String = "Select Photos", systemImage: String = "photo.on.rectangle",
                         maxSelectionCount: Int = 1, modifier: Modifier = .empty,
                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                         onPick: @escaping ([UIImage]) -> Void) {
    let delegate = remember(file: file, line: line, column: column) { PickerDelegate() }
    delegate.onImages = onPick
    let cb = rememberCallback(file: file, line: line, column: column) {
        var config = PHPickerConfiguration()
        config.selectionLimit = maxSelectionCount
        config.filter = .images
        let vc = PHPickerViewController(configuration: config)
        vc.delegate = delegate
        topPresenter()?.present(vc, animated: true)
    }
    PickerButton(title, systemImage: systemImage, modifier: modifier, cb: cb)
}
#endif

#if !os(tvOS)
/// SwiftUI's `.fileImporter(isPresented:allowedContentTypes:)` as a button: presents
/// UIDocumentPickerViewController (copies) and delivers the URLs.
public func FileImporter(_ title: String = "Import File", systemImage: String = "folder", allowedContentTypes: [UTType] = [.item],
                         allowsMultipleSelection: Bool = false, modifier: Modifier = .empty,
                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                         onPick: @escaping ([URL]) -> Void) {
    let delegate = remember(file: file, line: line, column: column) { PickerDelegate() }
    delegate.onURLs = onPick
    let cb = rememberCallback(file: file, line: line, column: column) {
        let vc = UIDocumentPickerViewController(forOpeningContentTypes: allowedContentTypes, asCopy: true)
        vc.allowsMultipleSelection = allowsMultipleSelection
        vc.delegate = delegate
        topPresenter()?.present(vc, animated: true)
    }
    PickerButton(title, systemImage: systemImage, modifier: modifier, cb: cb)
}
#endif

func PickerButton(_ title: String, systemImage: String, modifier: Modifier, cb: Callback) {
    Row(modifier.graphicsLayer { $0.alpha = cb.isPressed ? 0.3 : 1 }.clickable(cb, role: .button)
            .semantics(mergeDescendants: true) { $0.contentDescription = title }, spacing: 6, verticalAlignment: .center) {
        Icon(systemName: systemImage, contentDescription: nil, pointSize: 17, tint: currentTint)
        Text(title, color: currentTint)
    }
}

/// The view controller to present system pickers from (the key window's topmost presented controller).
func topPresenter() -> UIViewController? {
    guard let root = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
            .flatMap(\.windows).first(where: \.isKeyWindow)?.rootViewController else { return nil }
    var top = root
    while let p = top.presentedViewController { top = p }
    return top
}

#if !os(tvOS)
final class PickerDelegate: NSObject, PHPickerViewControllerDelegate, UIDocumentPickerDelegate {
    var onImages: ([UIImage]) -> Void = { _ in }
    var onURLs: ([URL]) -> Void = { _ in }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard !results.isEmpty else { return }
        var images = [UIImage?](repeating: nil, count: results.count)
        let group = DispatchGroup()
        for (i, r) in results.enumerated() where r.itemProvider.canLoadObject(ofClass: UIImage.self) {
            group.enter()
            r.itemProvider.loadObject(ofClass: UIImage.self) { obj, _ in
                DispatchQueue.main.async { images[i] = obj as? UIImage; group.leave() }
            }
        }
        group.notify(queue: .main) { [weak self] in self?.onImages(images.compactMap { $0 }) }
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { onURLs(urls) }
}
#endif
#endif
