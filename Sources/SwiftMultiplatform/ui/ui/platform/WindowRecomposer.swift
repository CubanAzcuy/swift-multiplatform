/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: the views that share a recomposer, and who sends its frames. The window's glue is in WindowRecomposer.android.swift and .kt.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A view that composes with a recomposer it may share.
protocol RecomposerHost: AnyObject {
    /// Asks for a frame of this view.
    func frameWanted()
    /// Runs `body`, which composes something of this view's, with this view as the one Swift's calls are about.
    func compose(_ body: () -> Void)
}

/// The views of one recomposer. A window has one recomposer for all its ComposeViews, and a view given a parent context
/// joins the parent's. With one view the view's own frames drive the recomposer. With more, the window's clock does
/// (`clock`, Compose's AndroidUiDispatcher): everything composes once, before any view lays out and draws.
final class RecomposerViews {
    private unowned let recomposer: Recomposer
    private struct Member { weak var view: RecomposerHost?; let id: ObjectIdentifier; var isDetached = false }
    private var members: [Member] = []
    /// What heard the recomposer before any view did, still told.
    private let before: (() -> Void)?
    /// Asks the window for a frame of its own; nil where there is no window clock: each view's frames send it then.
    var clock: (() -> Void)? { didSet { if clock != nil, usesClock { request() } } }
    /// Compose's `pauseCompositionFrameClock`: the window is stopped.
    var isPaused = false { didSet { if oldValue, !isPaused { request() } } }
    private var lastFrame = Int64.min

    private init(_ recomposer: Recomposer) {
        self.recomposer = recomposer
        before = recomposer.onFrameRequested
    }

    static func of(_ recomposer: Recomposer) -> RecomposerViews {
        if let views = recomposer.views as? RecomposerViews { return views }
        let views = RecomposerViews(recomposer)
        recomposer.views = views
        recomposer.onFrameRequested = { [unowned views] in views.request() }
        return views
    }

    private var views: [RecomposerHost] { members.compactMap(\.view) }
    var count: Int { views.count }
    /// The window sends the frames: several views, or one that is not attached and so has no frames of its own.
    var usesClock: Bool { clock != nil && (count > 1 || members.contains { $0.isDetached && $0.view != nil }) }

    func join(_ view: RecomposerHost) {
        members.removeAll { $0.view == nil || $0.id == ObjectIdentifier(view) }
        members.append(Member(view: view, id: ObjectIdentifier(view)))
        shared()
        // What waited for the first view's frame now waits for the window's.
        if count > 1, recomposer.frameClock.hasAwaiters || recomposer.hasPendingWork { request() }
    }

    func leave(_ view: RecomposerHost) {
        members.removeAll { $0.view == nil || $0.id == ObjectIdentifier(view) }
        shared()
        // The view that stays takes over what the window's clock was to do.
        if count == 1, recomposer.frameClock.hasAwaiters || recomposer.hasPendingWork { request() }
    }

    /// The view left its window but keeps its content (a pool, `DisposeOnViewTreeLifecycleDestroyed`), or came back.
    func setDetached(_ view: RecomposerHost, _ isDetached: Bool) {
        guard let i = members.firstIndex(where: { $0.id == ObjectIdentifier(view) }), members[i].isDetached != isDetached else { return }
        members[i].isDetached = isDetached
        if recomposer.frameClock.hasAwaiters || recomposer.hasPendingWork { request() }
    }

    /// Only a shared recomposer pays for choosing the view of each composition.
    private func shared() {
        recomposer.around = count < 2 ? nil : { composition, body in
            guard let view = (composition.rootNode as? LayoutNode)?.rootOwner as? RecomposerHost else { return body() }
            view.compose(body)
        }
    }

    func request() {
        before?()
        if usesClock { clock?() } else { for view in views { view.frameWanted() } }
    }

    /// The window clock's frame: animations and recomposition for every view. Once for each vsync, not while paused.
    func tick(_ nanos: Int64) {
        guard !isPaused, nanos > lastFrame else { return }
        lastFrame = nanos
        recomposer.frameClock.sendFrame(nanos)
        recomposer.performRecompose(deferMovableContent: true)
        // Movable content on its way arrives, or is given up, after the views' layout.
        if recomposer.hasMovableContentInFlight { for view in views { view.frameWanted() } }
        if recomposer.frameClock.hasAwaiters || recomposer.hasPendingWork { request() }
    }

    /// The part of a view's own frame that moves the animation clock: nothing while the window clock does it, and once for
    /// each vsync where several views have frames of their own.
    func viewFrame(_ nanos: Int64) {
        // One view with frames of its own, the usual case: nothing to look through.
        if members.count == 1, !members[0].isDetached { return recomposer.frameClock.sendFrame(nanos) }
        if usesClock { return }
        if count > 1 {
            guard nanos > lastFrame else { return }
            lastFrame = nanos
        }
        recomposer.frameClock.sendFrame(nanos)
    }
}
#endif
