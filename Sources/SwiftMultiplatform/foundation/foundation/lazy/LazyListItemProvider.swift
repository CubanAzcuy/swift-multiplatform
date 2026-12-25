/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 *
 * Modified for SwiftMultiplatform: the derived state of rememberLazyListItemProviderLambda is kept by hand, so that the DSL always
 * runs inside the composition, and it also hears of @Observable and ObservableObject changes.
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(Observation)
import Observation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What `observedObject` posts when its object is about to change. Nobody says what a plain object's readers were.
let externalModelChanges = ExternalModelChanges()
final class ExternalModelChanges {
    private(set) var count = 0
    private var observer: NSObjectProtocol?
    init() {
        observer = NotificationCenter.default.addObserver(forName: Notification.Name("SwiftMultiplatform.observedObjectChanged"),
                                                          object: nil, queue: nil) { [weak self] _ in self?.count &+= 1 }
    }
}

/// Compose's rememberLazyListItemProviderLambda: the list's content block is derived state. It runs again when what it captured changed
/// (as strong skipping compares a lambda), when a state it read changed, or when the composition locals did; not on every composition.
final class LazyListItemProviderState {
    private struct Block { let f: (LazyListScope) -> Void }
    private var block: Block?
    private var cached: LazyItemProvider?
    /// Something the block read has changed.
    private var isStale = false
    /// Counts the runs, so that an old run's @Observable tracking says nothing about a newer one.
    private var run = 0
    private var externalChanges = 0
    private weak var scope: RecomposeScope?
    /// What the observer knows this by. It holds it strongly, and this holds the observer.
    private final class Token { weak var owner: LazyListItemProviderState? }
    private let token = Token()
    private lazy var observer: SnapshotStateObserver = {
        let o = SnapshotStateObserver { f in if Thread.isMainThread { f() } else { DispatchQueue.main.async(execute: f) } }
        o.start()
        return o
    }()

    func provider(_ content: @escaping (LazyListScope) -> Void, localsUnchanged: Bool, scope: RecomposeScope?) -> LazyItemProvider {
        self.scope = scope
        let next = Block(f: content)
        // Without a scope to invalidate nothing would hear of a change: run every time.
        if let cached, scope != nil, !isStale, localsUnchanged, externalChanges == externalModelChanges.count,
           let block, closuresEqual(in: block, next) {
            return cached
        }
        block = next
        isStale = false
        externalChanges = externalModelChanges.count
        run &+= 1
        let list = LazyListScope()
        token.owner = self
        observer.observeReads(token, onValueChangedForScope: { $0.owner?.invalidate() }) { track { content(list) } }
        let provider = LazyItemProvider(list.intervals)
        cached = provider
        return provider
    }

    private func invalidate() {
        isStale = true
        scope?.invalidate()
    }

    private func track(_ body: () -> Void) {
        #if canImport(Observation)
        if ComposeObservation.isAutomaticTrackingEnabled {
            let current = run
            withObservationTracking(body, onChange: { [weak self] in
                DispatchQueue.main.async { if let self, self.run == current { self.invalidate() } }
            })
            return
        }
        #endif
        body()
    }
}
#endif
