#if canImport(UIKit)
import UIKit

// `BasicTextField` on an Apple TV, and the keyboard it and Cupertino's fields open.

package final class TVKeyboard: NSObject, UITextFieldDelegate {
    private final class Field: UITextField { override var canBecomeFocused: Bool { false } }
    private static var current: TVKeyboard?
    private let field = Field(), done: (String, Bool) -> Void
    private var returned = false
    private weak var view: ComposeView?
    private weak var target: FocusTargetNode?

    package static func open(in host: UIView, text: String, placeholder: String, secure: Bool, options: KeyboardOptions, done: @escaping (String, Bool) -> Void) {
        current?.field.resignFirstResponder()
        let k = TVKeyboard(done: done), f = k.field
        k.view = host as? ComposeView
        k.target = k.view?.focusOwner.focused
        f.text = text; f.placeholder = placeholder; f.isSecureTextEntry = secure; f.delegate = k
        f.keyboardType = options.keyboardType.ui; f.returnKeyType = options.imeAction.returnKey; f.textContentType = options.textContentType
        f.autocapitalizationType = options.capitalization.ui
        f.autocorrectionType = options.autoCorrectEnabled.map { $0 ? .yes : .no } ?? .default
        f.alpha = 0; f.isAccessibilityElement = false
        host.addSubview(f)
        current = k
        f.becomeFirstResponder()
    }
    private init(done: @escaping (String, Bool) -> Void) { self.done = done }

    package func textFieldShouldReturn(_ textField: UITextField) -> Bool { returned = true; textField.resignFirstResponder(); return true }
    package func textFieldDidEndEditing(_ textField: UITextField) {
        done(textField.text ?? "", returned)
        // The keyboard took the focus; it goes back to the field.
        DispatchQueue.main.async { [self] in
            field.removeFromSuperview()
            if Self.current === self { Self.current = nil }
            if let target, view?.focusOwner.focused == nil { target.requestFocus() }
            view?.setNeedsFocusUpdate(); view?.updateFocusIfNeeded()
        }
    }
}

// MARK: BasicTextField

/// `BasicTextField` with the remote: no look of its own, select opens the TV's keyboard. What is typed goes through the field's transformation.
func TVBasicField(state: TextFieldState, modifier: Modifier, enabled: Bool, readOnly: Bool, inputTransformation: InputTransformation?, textStyle: TextStyle,
                  keyboardOptions: KeyboardOptions, onKeyboardAction: KeyboardActionHandler?, lineLimits: TextFieldLineLimits, decorator: TextFieldDecorator?,
                  outputTransformation: OutputTransformation?, mask: Character?, onValueChange: ((TextFieldState) -> Void)?, interactionSource: MutableInteractionSource?,
                  file: StaticString, line: UInt, column: UInt) {
    let host = LocalView.current, value = state.text
    let shown: String
    if let mask { shown = String(repeating: String(mask), count: value.count) }
    else if let visual = outputTransformation as? VisualOutput { shown = visual.shown(value).0.text }
    else if let transformation = outputTransformation {
        let b = TextFieldBuffer(text: value, selection: state.selection)
        transformation.transformOutput(b)
        shown = b.text
    } else { shown = value }
    let press = rememberCallback(file: file, line: line, column: column) { [weak host] in
        guard let host else { return }
        TVKeyboard.open(in: host, text: state.text, placeholder: "", secure: mask != nil, options: keyboardOptions) { typed, returned in
            if typed != state.text {
                let b = TextFieldBuffer(text: state.text, selection: state.selection, composition: nil)
                b.replace(0, b.length, typed); b.placeCursorAtEnd()
                state.commit(b, undoable: true, transformation: inputTransformation)
                onValueChange?(state)
            }
            if returned { onKeyboardAction?({}) }
        }
    }
    let base = modifier.semantics(mergeDescendants: true) {
        $0.editableText = shown
        if mask != nil { $0.password() }
        if !enabled { $0.disabled() }
    }
    // As a theme's `Text` draws it: in the content colour, as a bar while redacted.
    let inner: () -> Void = {
        let ink = textStyle.color ?? LocalContentColor.current, redacted = LocalRedactionReasons.current.contains(.placeholder)
        let box = remember(file: file, line: line, column: column) { TextLayoutBox() }
        BasicText(shown, modifier: redacted ? Modifier.fillMaxWidth().drawBehind { Redaction.bars($0, box.layout, ink) } : .fillMaxWidth(), style: textStyle,
                  onTextLayout: { box.layout = $0 }, overflow: .ellipsis, maxLines: lineLimits == .singleLine ? 1 : .max, color: { redacted ? .transparent : ink })
    }
    // Focus and the select button are told to the app's source, as the phone's field tells them.
    let pressable = interactionSource.map {
        base.clickable(interactionSource: $0, indication: nil, file: file, line: line, column: column, onClick: press.fn)
    } ?? base.clickable(press)
    Box(enabled && !readOnly ? pressable : base) { if let decorator { decorator(inner) } else { inner() } }
}
#endif
