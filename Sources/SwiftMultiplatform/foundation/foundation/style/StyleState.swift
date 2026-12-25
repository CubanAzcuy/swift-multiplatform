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
// Modified for SwiftMultiplatform: translated to Swift: interactions come through InteractionSource.addObserver instead of a collected flow; the state flags are one MutableState.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

private let PressedStateMask = 1 << 0
private let HoveredStateMask = 1 << 1
private let FocusedStateMask = 1 << 2
private let SelectedStateMask = 1 << 3
private let EnabledStateMask = 1 << 4
private let ToggleStateShift = 5
private let ToggleStateOff = 0 << ToggleStateShift
private let ToggleStateOn = 1 << ToggleStateShift
private let ToggleStateIndeterminate = 2 << ToggleStateShift
private let ToggleStateMask = 3 << ToggleStateShift

/// The part of a key that doesn't depend on its value's type.
public class AnyStyleStateKey: Hashable {
    fileprivate init() {}
    public static func == (a: AnyStyleStateKey, b: AnyStyleStateKey) -> Bool { a === b }
    public func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
    fileprivate func process(_ interaction: Interaction, _ state: MutableStyleState) {}
}

public class StyleStateKey<T>: AnyStyleStateKey {
    let defaultValue: T
    public init(_ defaultValue: T) { self.defaultValue = defaultValue; super.init() }
    /// For a key of your own: change its value in `styleState` on an interaction that is not a press, hover or focus.
    open func processInteraction(_ interaction: Interaction, _ styleState: MutableStyleState) {}
    override fileprivate func process(_ interaction: Interaction, _ state: MutableStyleState) { processInteraction(interaction, state) }
    func getValueFrom(_ state: MutableStyleState) -> T { state.getCustomValue(self) }
    func setValueTo(_ value: T, _ state: MutableStyleState) { state.setCustomValue(self, value) }
}

private final class BooleanPredefinedKey: StyleStateKey<Bool>, PredefinedKey, CustomStringConvertible {
    let name: String
    let mask: Int
    init(_ name: String, _ mask: Int, defaultValue: Bool = false) {
        self.name = name; self.mask = mask
        super.init(defaultValue)
    }
    override func getValueFrom(_ state: MutableStyleState) -> Bool { state.getFlag(mask) }
    override func setValueTo(_ value: Bool, _ state: MutableStyleState) { state.updateFlags(mask, value ? mask : 0) }
    var description: String { "\(name) style key" }
}

private final class PredefinedToggleStateKey: StyleStateKey<ToggleableState>, PredefinedKey {
    override func getValueFrom(_ state: MutableStyleState) -> ToggleableState {
        switch state.flags.value & ToggleStateMask {
        case ToggleStateOn: return .on
        case ToggleStateOff: return .off
        default: return .indeterminate
        }
    }
    override func setValueTo(_ value: ToggleableState, _ state: MutableStyleState) {
        state.updateFlags(ToggleStateMask, value == .on ? ToggleStateOn : value == .off ? ToggleStateOff : ToggleStateIndeterminate)
    }
}

private protocol PredefinedKey {}

private let pressedKey: StyleStateKey<Bool> = BooleanPredefinedKey("Pressed", PressedStateMask)
private let hoveredKey: StyleStateKey<Bool> = BooleanPredefinedKey("Hovered", HoveredStateMask)
private let focusedKey: StyleStateKey<Bool> = BooleanPredefinedKey("Focused", FocusedStateMask)
private let selectedKey: StyleStateKey<Bool> = BooleanPredefinedKey("Selected", SelectedStateMask)
private let enabledKey: StyleStateKey<Bool> = BooleanPredefinedKey("Enabled", EnabledStateMask, defaultValue: true)
private let toggleKey: StyleStateKey<ToggleableState> = PredefinedToggleStateKey(.off)

public extension StyleStateKey where T == Bool {
    static var Pressed: StyleStateKey<Bool> { pressedKey }
    static var Hovered: StyleStateKey<Bool> { hoveredKey }
    static var Focused: StyleStateKey<Bool> { focusedKey }
    static var Selected: StyleStateKey<Bool> { selectedKey }
    static var Enabled: StyleStateKey<Bool> { enabledKey }
}

public extension StyleStateKey where T == ToggleableState {
    static var Toggle: StyleStateKey<ToggleableState> { toggleKey }
}

/// What a style asks about the component it is on. `MutableStyleState` is the only kind.
public class StyleState {
    fileprivate let flags = mutableStateOf(EnabledStateMask)
    fileprivate let customStates = SnapshotStateMap<AnyStyleStateKey, Any>()
    let interactionSource: InteractionSource?
    fileprivate init(source: InteractionSource?) { interactionSource = source }

    fileprivate func getFlag(_ mask: Int) -> Bool { flags.value & mask != 0 }
    fileprivate func updateFlags(_ mask: Int, _ values: Int) {
        let current = flags.untrackedValue, new = (current & ~mask) | values
        if current != new { flags.value = new }
    }
    fileprivate func flag(_ mask: Int) -> Bool { getFlag(mask) }
    public var isEnabled: Bool { flag(EnabledStateMask) }
    public var isFocused: Bool { flag(FocusedStateMask) }
    public var isHovered: Bool { flag(HoveredStateMask) }
    public var isPressed: Bool { flag(PressedStateMask) }
    public var isSelected: Bool { flag(SelectedStateMask) }
    public var isChecked: Bool { toggleKey.getValueFrom(self as! MutableStyleState) == .on }
    public var triStateToggle: ToggleableState { toggleKey.getValueFrom(self as! MutableStyleState) }
    public subscript<T>(key: StyleStateKey<T>) -> T { key.getValueFrom(self as! MutableStyleState) }
}

public final class MutableStyleState: StyleState {
    public init(_ interactionSource: InteractionSource?) { super.init(source: interactionSource) }

    override public var isEnabled: Bool { get { super.isEnabled } set { enabledKey.setValueTo(newValue, self) } }
    override public var isFocused: Bool { get { super.isFocused } set { focusedKey.setValueTo(newValue, self) } }
    override public var isHovered: Bool { get { super.isHovered } set { hoveredKey.setValueTo(newValue, self) } }
    override public var isPressed: Bool { get { super.isPressed } set { pressedKey.setValueTo(newValue, self) } }
    override public var isSelected: Bool { get { super.isSelected } set { selectedKey.setValueTo(newValue, self) } }
    override public var triStateToggle: ToggleableState { get { super.triStateToggle } set { toggleKey.setValueTo(newValue, self) } }
    override public var isChecked: Bool { get { super.isChecked } set { triStateToggle = newValue ? .on : .off } }
    override public subscript<T>(key: StyleStateKey<T>) -> T {
        get { key.getValueFrom(self) }
        set { key.setValueTo(newValue, self) }
    }
    public func remove<T>(_ key: StyleStateKey<T>) {
        precondition(!(key is PredefinedKey), "Cannot remove an internal StyleStateKey")
        customStates.removeValue(forKey: key)
    }
    func getCustomValue<T>(_ key: StyleStateKey<T>) -> T {
        guard let stored = customStates[key] else { return key.defaultValue }      // an optional T: nil `as? T` would be a value
        return stored as? T ?? key.defaultValue
    }
    func setCustomValue<T>(_ key: StyleStateKey<T>, _ value: T) { customStates[key] = value }

    /// Follows `source` until the returned closure is called.
    func processInteractions(_ source: InteractionSource) -> () -> Void {
        var presses: Set<ObjectIdentifier> = [], hovers: Set<ObjectIdentifier> = [], focuses: Set<ObjectIdentifier> = []
        isPressed = false
        isHovered = false
        isFocused = false
        let token = source.addObserver { [weak self] interaction in
            guard let self else { return }
            switch interaction {
            case let i as PressInteraction.Press: presses.insert(ObjectIdentifier(i)); isPressed = true
            case let i as PressInteraction.Release: presses.remove(ObjectIdentifier(i.press)); isPressed = !presses.isEmpty
            case let i as PressInteraction.Cancel: presses.remove(ObjectIdentifier(i.press)); isPressed = !presses.isEmpty
            case let i as HoverInteraction.Enter: hovers.insert(ObjectIdentifier(i)); isHovered = true
            case let i as HoverInteraction.Exit: hovers.remove(ObjectIdentifier(i.enter)); isHovered = !hovers.isEmpty
            case let i as FocusInteraction.Focus: focuses.insert(ObjectIdentifier(i)); isFocused = true
            case let i as FocusInteraction.Unfocus: focuses.remove(ObjectIdentifier(i.focus)); isFocused = !focuses.isEmpty
            default: for key in customStates.keys { key.process(interaction, self) }
            }
        }
        return { [weak source] in source?.removeObserver(token) }
    }
}

public extension StyleStateScope {
    func checked(_ block: () -> Void) { state(.Toggle, block) { _, state in state.isChecked } }
    func disabled(_ block: () -> Void) { state(.Enabled, block) { _, state in !state.isEnabled } }
    func focused(_ block: () -> Void) { state(.Focused, block) { _, state in state.isFocused } }
    func hovered(_ block: () -> Void) { state(.Hovered, block) { _, state in state.isHovered } }
    func pressed(_ block: () -> Void) { state(.Pressed, block) { _, state in state.isPressed } }
    func selected(_ block: () -> Void) { state(.Selected, block) { _, state in state.isSelected } }
    func triStateToggleOn(_ block: () -> Void) { state(.Toggle, block) { _, state in state.triStateToggle == .on } }
    func triStateToggleOff(_ block: () -> Void) { state(.Toggle, block) { _, state in state.triStateToggle == .off } }
    func triStateToggleIndeterminate(_ block: () -> Void) {
        state(.Toggle, block) { _, state in state.triStateToggle == .indeterminate }
    }
}

public func rememberUpdatedStyleState(_ interactionSource: InteractionSource?, file: StaticString = #fileID, line: UInt = #line,
                                      column: UInt = #column, _ block: (MutableStyleState) -> Void = { _ in }) -> StyleState {
    let state = remember(AnyHashable(interactionSource.map { ObjectIdentifier($0) }), file: file, line: line, column: column) {
        MutableStyleState(interactionSource)
    }
    block(state)
    return state
}
#endif
