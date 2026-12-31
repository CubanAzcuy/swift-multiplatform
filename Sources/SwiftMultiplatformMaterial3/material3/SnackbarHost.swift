/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; the message is given back by a checked continuation, and waiting ones queue up.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

public enum SnackbarResult { case dismissed, actionPerformed }
public enum SnackbarDuration {
    case short, long, indefinite
    func toMillis(hasAction: Bool, _ settings: AccessibilitySettings) -> Int64 {
        settings.calculateRecommendedTimeoutMillis(self == .short ? 4000 : self == .long ? 10000 : .max, containsIcons: true, containsText: true, containsControls: hasAction)
    }
}
public protocol SnackbarVisuals {
    var message: String { get }
    var actionLabel: String? { get }
    var withDismissAction: Bool { get }
    var duration: SnackbarDuration { get }
}
/// The message on the screen now.
public protocol SnackbarData: AnyObject {
    var visuals: SnackbarVisuals { get }
    func performAction()
    func dismiss()
}

/// Shows one message at a time; the others wait their turn.
public final class SnackbarHostState {
    public init() {}
    private struct Plain: SnackbarVisuals { let message: String, actionLabel: String?, withDismissAction: Bool, duration: SnackbarDuration }
    private final class Message: SnackbarData {
        let visuals: SnackbarVisuals
        private var answer: CheckedContinuation<SnackbarResult, Never>?, early: SnackbarResult?
        init(_ v: SnackbarVisuals) { visuals = v }
        func wait(_ c: CheckedContinuation<SnackbarResult, Never>) { if let early { c.resume(returning: early) } else { answer = c } }
        private func end(_ r: SnackbarResult) {
            guard early == nil else { return }
            early = r; answer?.resume(returning: r); answer = nil
        }
        func performAction() { end(.actionPerformed) }
        func dismiss() { end(.dismissed) }
    }
    private let current = mutableStateOf(Message?.none, policy: SnapshotMutationPolicy(equivalent: { $0 === $1 }))
    private var busy = false, waiting: [(turn: Turn, resume: CheckedContinuation<Void, Never>)] = []
    private final class Turn { var left = false }
    public var currentSnackbarData: SnackbarData? { current.value }

    /// Shows a message and waits until it is gone. Cancelling the task takes it away.
    @MainActor @discardableResult
    public func showSnackbar(_ message: String, actionLabel: String? = nil, withDismissAction: Bool = false, duration: SnackbarDuration? = nil) async -> SnackbarResult {
        await showSnackbar(Plain(message: message, actionLabel: actionLabel, withDismissAction: withDismissAction, duration: duration ?? (actionLabel == nil ? .short : .indefinite)))
    }
    @MainActor @discardableResult
    public func showSnackbar(_ visuals: SnackbarVisuals) async -> SnackbarResult {
        if busy {                                                               // handed over still busy
            // A cancelled one leaves the queue at once, as from a mutex.
            let turn = Turn()
            await withTaskCancellationHandler { await withCheckedContinuation { waiting.append((turn, $0)) } } onCancel: {
                Task { @MainActor in
                    if let i = self.waiting.firstIndex(where: { $0.turn === turn }) { turn.left = true; self.waiting.remove(at: i).resume.resume() }
                }
            }
            if turn.left { return .dismissed }
        }
        busy = true
        defer { current.value = nil; if waiting.isEmpty { busy = false } else { waiting.removeFirst().resume.resume() } }
        if Task.isCancelled { return .dismissed }
        let m = Message(visuals)
        current.value = m
        return await withTaskCancellationHandler { await withCheckedContinuation { m.wait($0) } } onCancel: { Task { @MainActor in m.dismiss() } }
    }
}

/// Where a scaffold's messages appear and disappear.
public func SnackbarHost(_ hostState: SnackbarHostState, modifier: Modifier = .empty, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, snackbar: @escaping (SnackbarData) -> Void = { Snackbar($0) }) {
    restartable(siteKey(file, line, column), [hostState, modifier, SameFunction(snackbar)]) {
        let data = hostState.currentSnackbarData, settings = LocalAccessibilityManager.current
        LaunchedEffect(data.map { AnyHashable(ObjectIdentifier($0)) } ?? AnyHashable(0), file: file, line: line, column: column) { _ in
            guard let data else { return }
            let time = data.visuals.duration.toMillis(hasAction: data.visuals.actionLabel != nil, settings)
            if time > 1 << 40 { return }
            try? await delay(Int(time))
            if !Task.isCancelled { data.dismiss() }
        }
        fadeInFadeOutWithScale(data, modifier, file, line, column, snackbar)
    }
}

private final class FadeInFadeOutState {
    var current: ObjectIdentifier?, items: [SnackbarData] = []
    let changed = mutableStateOf(0)
}

/// The new message grows in while the old one shrinks away under it.
private func fadeInFadeOutWithScale(_ current: SnackbarData?, _ modifier: Modifier, _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping (SnackbarData) -> Void) {
    let state = remember(file: file, line: line, column: column) { FadeInFadeOutState() }, id = current.map { ObjectIdentifier($0) }
    if id != state.current {
        state.current = id
        if let current, !state.items.contains(where: { $0 === current }) { state.items.append(current) }
    }
    Box(modifier, file: file, line: line, column: column) {
        _ = state.changed.value
        for item in state.items {
            key(ObjectIdentifier(item)) {
                let visible = ObjectIdentifier(item) == id, fade = MotionSchemeKeyTokens.fastEffects, grow = MotionSchemeKeyTokens.fastSpatial
                let alpha = remember { Animatable(visible ? Float(0) : 1) }, scale = remember { Animatable(visible ? Float(0.8) : 1) }
                LaunchedEffect(visible) { _ in
                    _ = await alpha.animateTo(visible ? 1 : 0, animationSpec: fade)
                    if !Task.isCancelled, ObjectIdentifier(item) != state.current { state.items.removeAll { $0 === item }; state.changed.value += 1 }
                }
                LaunchedEffect(visible) { _ in _ = await scale.animateTo(visible ? 1 : 0.8, animationSpec: grow) }
                Box(Modifier.empty.graphicsLayer { let s = CGFloat(scale.value); $0.scaleX = s; $0.scaleY = s; $0.alpha = CGFloat(alpha.value) }.semantics { s in
                    if visible { s.liveRegion = .polite }
                    s.dismiss { item.dismiss(); return true }
                    s.paneTitle = composeString("m3c_snackbar_pane_title", "Alert")
                }) { content(item) }
            }
        }
    }
}
#endif
