#if canImport(UIKit)
import UIKit
#endif
import Foundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import UniformTypeIdentifiers

/// §6 test bed: pointerInput gesture detectors, focus + keyboard, Popup/Dialog, custom Layout,
/// BoxWithConstraints, intrinsic sizes and RTL. Rows are FlowRows so the screen wraps on iPhone.
@Composable
func InputScreen() {
    Recompositions.track("InputScreen")
    let rtl = remember { mutableStateOf(false) }
    let log: SnapshotStateList<String> = remember { mutableStateListOf() }

    CompositionLocalProvider(LocalLayoutDirection.provides(rtl.value ? .rtl : .ltr)) {
        Column(Modifier.fillMaxSize().padding(24).verticalScroll(rememberScrollState()), spacing: 16) {
            ScreenHeader(title: "Input & layout",
                         subtitle: "Drag, pinch, double-tap, long-press; Tab moves focus; popups and dialogs.")
            FlowRow(horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8)) {
                Button(rtl.value ? "LTR" : "RTL") { rtl.value.toggle() }
                Button("Clear log") { log.removeAll() }
            }
            InteractionRow(log: log)
            GestureRow(log: log)
            FocusRow(log: log)
            OverlayRow(log: log)
            InteropRow(log: log)
            LayoutRow()
            LogView(log: log, size: Modifier.height(300))     // a weight has no room to share in a scrolling column
        }
    }
}

@Composable
func GestureRow(log: SnapshotStateList<String>) {
    let drag = remember { mutableStateOf(CGPoint.zero) }
    let scale = remember { mutableStateOf(CGFloat(1)) }
    let rotation = remember { mutableStateOf(CGFloat(0)) }
    let taps = remember { mutableStateOf("tap me") }

    FlowRow(horizontalArrangement: .spacedBy(16), verticalArrangement: .spacedBy(16)) {
        // detectDragGestures: moves the square (wins over the scroll container's pan).
        Box(Modifier.size(160, 120).background(Color(0.5, 0.5, 0.5, 0.15), cornerRadius: 12)) {
            Box(Modifier
                .offset { drag.value }
                .size(56)
                .semantics { $0.contentDescription = "drag square" }
                .background(Color(0.2, 0.5, 1), cornerRadius: 10)
                .pointerInput("drag") { scope in
                    try await scope.detectDragGestures(onDragEnd: { log.append("drag end") }) { change, amount in
                        change.consume()
                        drag.value = CGPoint(x: drag.value.x + amount.x, y: drag.value.y + amount.y)
                    }
                })
        }
        Text("square \(Int(drag.value.x)),\(Int(drag.value.y))", size: 12, role: .mono, color: .gray)
        // detectTransformGestures: pinch / rotate (trackpad pinch on Mac arrives as touches on iPad only).
        Box(Modifier
            .size(120)
            .graphicsLayer { $0.scaleX = scale.value; $0.scaleY = scale.value; $0.rotationZ = rotation.value }
            .background(Color(1, 0.55, 0.2), cornerRadius: 16)
            .pointerInput("transform") { scope in
                try await scope.detectTransformGestures { _, _, zoom, rot in
                    scale.value = min(4, max(0.3, scale.value * zoom))
                    rotation.value += rot
                }
            }, contentAlignment: .center) {
            Text(String(format: "pinch %.1f×", scale.value), color: Color(1, 1, 1))
        }
        // detectTapGestures: tap / double tap / long press.
        Box(Modifier
            .size(140, 120)
            .background(Color(0.3, 0.75, 0.4), cornerRadius: 16)
            .pointerHoverIcon(.hand)
            .pointerInput("taps") { scope in
                try await scope.detectTapGestures(
                    onDoubleTap: { _ in taps.value = "double tap"; log.append("double tap") },
                    onLongPress: { _ in taps.value = "long press"; log.append("long press") },
                    onTap: { p in taps.value = "tap \(Int(p.x)),\(Int(p.y))" })
            }, contentAlignment: .center) {
            Text(taps.value, color: Color(1, 1, 1))
        }
    }
}

@Composable
func FocusRow(log: SnapshotStateList<String>) {
    let first = remember { FocusRequester() }
    FlowRow(horizontalArrangement: .spacedBy(12), verticalArrangement: .spacedBy(12)) {
        Button("Focus first") { _ = first.requestFocus() }
        for i in 0..<4 {
            FocusBox(index: i, requester: i == 0 ? first : nil, log: log)
        }
    }
}

@Composable
func FocusBox(index: Int, requester: FocusRequester?, log: SnapshotStateList<String>) {
    let focused = remember { mutableStateOf(false) }
    var m = Modifier.empty
    if let requester { m = m.focusRequester(requester) }
    Box(m
        .onFocusChanged { focused.value = $0.isFocused }
        .onKeyEvent { e in
            if e.type == .keyDown, e.key == .Enter { log.append("Enter on box \(index)"); return true }
            return false
        }
        .focusable()
        .size(64, 44)
        .border(focused.value ? 3 : 1, focused.value ? Color(0.2, 0.5, 1) : Color(0.5, 0.5, 0.5), shape: .rounded(8))
        .semantics { $0.contentDescription = "Focus box \(index)" }
        .testTag("focus\(index)"), contentAlignment: .center) {
        Text("\(index)")
    }
}

@Composable
func OverlayRow(log: SnapshotStateList<String>) {
    let popup = remember { mutableStateOf(false) }
    let dialog = remember { mutableStateOf(false) }
    FlowRow(horizontalArrangement: .spacedBy(12), verticalArrangement: .spacedBy(12)) {
        Box {
            Button(popup.value ? "Hide popup" : "Show popup") { popup.value.toggle() }
            if popup.value {
                Popup(alignment: .topStart, offset: CGPoint(x: 0, y: 48), onDismissRequest: { popup.value = false }) {
                    Column(Modifier.background(.both(Color(0.9, 0.9, 0.92), Color(0.15, 0.15, 0.17)), cornerRadius: 10).padding(12), spacing: 8) {
                        Text("Popup content", color: LocalColorScheme.current.label)
                        Button("Pick") { log.append("picked from popup"); popup.value = false }
                    }
                }
            }
        }
        Button("Show dialog") { dialog.value = true }
        if dialog.value {
            Dialog(onDismissRequest: { dialog.value = false; log.append("dialog dismissed") }) {
                Column(Modifier.background(.both(Color(1, 1, 1), Color(0.15, 0.15, 0.17)), cornerRadius: 14).padding(20), spacing: 12) {
                    Text("A Compose Dialog", style: nil, size: 20, fontWeight: .semiBold)
                    Text("Tap outside or press Escape to dismiss.")
                    Button("OK") { dialog.value = false; log.append("dialog OK") }
                }
            }
        }
    }
}

/// UIKitView interop: the native view sits above Compose content; a Popup opened over it renders in the
/// overlay host, above the native view (`MC_INTEROP_POPUP=1` opens it at launch).
@Composable
func InteropRow(log: SnapshotStateList<String>) {
    let popup = remember { mutableStateOf(ProcessInfo.processInfo.environment["MC_INTEROP_POPUP"] != nil) }
    Column(spacing: 8) {
        Text("UIKit interop", size: 15, fontWeight: .semiBold)
        Box {
            UIKitView(factory: { () -> UIView in
                let v = UIView()
                v.backgroundColor = .systemTeal
                v.layer.cornerRadius = 12
                let label = UILabel()
                label.text = "Native UIView + UISwitch"
                label.textColor = .white
                label.frame = CGRect(x: 16, y: 14, width: 260, height: 22)
                v.addSubview(label)
                let sw = UISwitch()
                sw.frame.origin = CGPoint(x: 16, y: 48)
                v.addSubview(sw)
                return v
            }, modifier: Modifier.size(300, 100))
            Button(popup.value ? "Hide popup" : "Popup over native", modifier: Modifier.offset(x: 310, y: 30)) { popup.value.toggle() }
            if popup.value {
                Popup(alignment: .topStart, offset: CGPoint(x: 150, y: 40), onDismissRequest: { popup.value = false }) {
                    Column(Modifier.shadow(8, shape: RoundedCornerShape(10)).background(.both(Color(0.9, 0.9, 0.92), Color(0.15, 0.15, 0.17)), cornerRadius: 10).padding(12), spacing: 8) {
                        Text("Compose popup above UIKit", color: LocalColorScheme.current.label)
                        Button("Pick") { log.append("picked over native view"); popup.value = false }
                    }
                }
            }
        }
    }
}

@Composable
func LayoutRow() {
    FlowRow(horizontalArrangement: .spacedBy(16), verticalArrangement: .spacedBy(16)) {
        // Custom Layout: staggered placement.
        Layout(Modifier.background(Color(0.5, 0.5, 0.5, 0.12), cornerRadius: 8).padding(8), content: {
            for i in 0..<4 { Box(Modifier.size(28).background(Color(0.6, 0.3, 0.9, 1.0 - Float(i) * 0.2), cornerRadius: 6)) }
        }) { measurables, constraints in
            let placeables = measurables.map { $0.measure(constraints.copy(minWidth: 0, minHeight: 0)) }
            let w = placeables.reduce(0) { $0 + $1.width }
            let h = (placeables.map(\.height).max() ?? 0) * 2
            return layout(w, h) { _ in
                var x: CGFloat = 0
                for (i, p) in placeables.enumerated() {
                    p.placeRelative(x: x, y: i % 2 == 0 ? 0 : h / 2)
                    x += p.width
                }
            }
        }
        // BoxWithConstraints: content depends on the incoming size.
        BoxWithConstraints(Modifier.width(180).height(60).background(Color(0.2, 0.6, 0.6, 0.2), cornerRadius: 8),
                           contentAlignment: .center) { c in
            Text(c.maxW > 150 ? "wide: \(Int(c.maxW))pt" : "narrow")
        }
        // Intrinsics: both columns as tall as the tallest.
        Row(Modifier.height(IntrinsicSize.min).background(Color(0.9, 0.6, 0.2, 0.15), cornerRadius: 8).padding(8), spacing: 8) {
            Text("short")
            Box(Modifier.width(2).fillMaxHeight().background(Color(0.9, 0.5, 0.1)))
            Text("a longer\nthree line\ntext")
        }
    }
}

/// §11.1: InteractionSource, Indication, combinedClickable, toggleable/selectable.
@Composable
func InteractionRow(log: SnapshotStateList<String>) {
    let source = remember { MutableInteractionSource() }
    let pressed = source.collectIsPressedAsState()
    let hovered = source.collectIsHoveredAsState()
    let on = remember { mutableStateOf(false) }
    let choice = remember { mutableStateOf(0) }
    LaunchedEffect("press-demo") { _ in
        // MC_PRESS=1 holds a press on the first row so a screenshot shows the highlight.
        if ProcessInfo.processInfo.environment["MC_PRESS"] == "1" {
            source.emit(PressInteraction.Press(pressPosition: .zero))
        }
    }
    Column(spacing: 8) {
        Text("Interactions: \(pressed.value ? "pressed" : "idle")\(hovered.value ? ", hovered" : "")", size: 13, fontWeight: .semiBold)
        Text("Row with shared InteractionSource (iOS highlight)", modifier: Modifier
            .fillMaxWidth()
            .clickable(interactionSource: source, indication: HighlightIndication()) { log.append("row click") }
            .hoverable(source)
            .padding(12))
        Text("combinedClickable: tap / double / long", modifier: Modifier
            .fillMaxWidth()
            .combinedClickable(onLongClick: { log.append("long click") }, onDoubleClick: { log.append("double click") }) {
                log.append("click")
            }
            .padding(12))
        AnchoredRow()
        DragDropRow()
        MagnifierRow()
        Row(spacing: 12) {
            Text(on.value ? "☑︎ toggleable on" : "☐ toggleable off", modifier: Modifier
                .toggleable(value: on.value, role: .checkbox) { on.value = $0 }.padding(8))
            Row(Modifier.selectableGroup(), spacing: 8) {
                for (i, label) in ["A", "B", "C"].enumerated() {
                    Text((choice.value == i ? "◉ " : "○ ") + label, modifier: Modifier
                        .selectable(selected: choice.value == i, role: .radioButton) { choice.value = i }.padding(8))
                }
            }
        }
    }
}

enum DragSide: Hashable { case start, end }

/// §11.2.3: anchoredDraggable thumb (drag or fling past half way, or tap the buttons).
@Composable
func AnchoredRow() {
    let state = remember { AnchoredDraggableState(initialValue: DragSide.start,
                                                  anchors: DraggableAnchors { $0.at(.start, 0); $0.at(.end, 140) }) }
    let scope = rememberCoroutineScope()
    Row(spacing: 12) {
        Box(Modifier.size(200, 60).background(Color(0.5, 0.5, 0.5, 0.2), cornerRadius: 30)) {
            Box(Modifier
                .offset { CGPoint(x: state.offset.isNaN ? 0 : state.offset, y: 0) }
                .size(60)
                .semantics { $0.contentDescription = "thumb" }
                .anchoredDraggable(state, orientation: .horizontal)
                .background(state.targetValue == .end ? Color(0.2, 0.8, 0.4) : Color(0.9, 0.9, 0.95), cornerRadius: 30))
        }
        Button("Toggle") {
            _ = scope.launch { await state.animateTo(state.currentValue == .start ? .end : .start) }
        }
        Text("\(state.currentValue)", size: 13)
    }
}

/// System drag and drop: long-press the chip, drag it onto the box (works across apps too).
final class DropBoxTarget: DragAndDropTarget {
    let text: MutableState<String>
    let hovering: MutableState<Bool>
    init(_ t: MutableState<String>, _ h: MutableState<Bool>) { text = t; hovering = h }
    func onDrop(_ event: DragAndDropEvent) -> Bool {
        if let s = event.localObjects.first as? String { text.value = "Dropped: \(s)" }
        else { event.loadStrings { [text] strs in DispatchQueue.main.async { text.value = "Dropped: \(strs.first ?? "?")" } } }
        return true
    }
    func onEntered(_ event: DragAndDropEvent) { hovering.value = true }
    func onExited(_ event: DragAndDropEvent) { hovering.value = false }
    func onEnded(_ event: DragAndDropEvent) { hovering.value = false }
}

@Composable
func DragDropRow() {
    let dropped = remember { mutableStateOf("Drop text here") }
    let hovering = remember { mutableStateOf(false) }
    let target = remember { DropBoxTarget(dropped, hovering) }
    Row(spacing: 12) {
        Text("Drag me", modifier: Modifier.dragAndDropSource { _ in .text("Hello from SwiftMultiplatform") }
                .background(.blue, cornerRadius: 12).padding(14), size: 16, color: .white)
        Box(Modifier.weight(1).height(56)
                .dragAndDropTarget(shouldStartDragAndDrop: { $0.hasItems(conformingTo: .plainText) }, target: target)
                .background(hovering.value ? .both(Color(0.75, 0.93, 0.8), Color(0.2, 0.5, 0.3)) : .card, cornerRadius: 12), contentAlignment: .center) {
            Text(dropped.value, size: 14, color: .gray)
        }
    }
}

/// Drag over the text to show the system loupe (Modifier.magnifier → UITextLoupeSession).
@Composable
func MagnifierRow() {
    let at = remember { mutableStateOf(ProcessInfo.processInfo.environment["MC_LOUPE"] != nil ? CGPoint(x: 90, y: 28) : MagnifierDefaults.unspecified) }
    Text("Drag here to magnify: The quick brown fox jumps over the lazy dog.",
         modifier: Modifier.fillMaxWidth()
            .pointerInput("loupe") { scope in
                try await scope.detectDragGestures(onDragStart: { at.value = $0 }, onDragEnd: { at.value = MagnifierDefaults.unspecified },
                                                   onDragCancel: { at.value = MagnifierDefaults.unspecified }) { change, _ in at.value = change.position }
            }
            .magnifier(sourceCenter: { at.value })
            .background(.card, cornerRadius: 12).padding(14), size: 16)
}
