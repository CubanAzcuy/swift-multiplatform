/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. A state that invalidated a scope is given by its `ObjectIdentifier`.

public protocol CompositionRegistrationObserver: AnyObject {
    func onCompositionRegistered(_ composition: any ObservableComposition)
    func onCompositionUnregistered(_ composition: any ObservableComposition)
}

/// Hears what a composition does. Called where it composes.
public protocol CompositionObserver: AnyObject {
    func onBeginComposition(_ composition: any ObservableComposition)
    func onScopeEnter(_ scope: RecomposeScope)
    func onReadInScope(_ scope: RecomposeScope, _ value: AnyObject)
    func onScopeExit(_ scope: RecomposeScope)
    func onEndComposition(_ composition: any ObservableComposition)
    /// `value` is nil for `invalidate()`, else the `ObjectIdentifier` of the state that changed.
    func onScopeInvalidated(_ scope: RecomposeScope, _ value: Any?)
    func onScopeDisposed(_ scope: RecomposeScope)
}

public protocol CompositionObserverHandle: AnyObject {
    func dispose()
}

public protocol ObservableComposition: AnyObject {
    /// One observer at a time; it hears from the next pass on.
    @discardableResult func setObserver(_ observer: CompositionObserver) -> CompositionObserverHandle
}

final class ObserverDisposal: CompositionObserverHandle {
    private var action: (() -> Void)?
    init(_ action: @escaping () -> Void) { self.action = action }
    func dispose() { action?(); action = nil }
}

extension Composition: ObservableComposition {
    @discardableResult public func setObserver(_ observer: CompositionObserver) -> CompositionObserverHandle {
        self.observer = observer
        return ObserverDisposal { [weak self, weak observer] in if self?.observer === observer { self?.observer = nil } }
    }
}

public extension Recomposer {
    /// Hears of the compositions of this recomposer, the ones there are now first.
    func observe(_ observer: CompositionRegistrationObserver) -> CompositionObserverHandle {
        addCompositionRegistrationObserver(observer)
    }
}
