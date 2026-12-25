/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

// androidx.lifecycle:lifecycle-viewmodel + lifecycle-viewmodel-compose.
//
//   final class SearchViewModel: ViewModel {
//       let query = mutableStateOf("")
//       func search() { viewModelScope.launch { … } }      // cancelled in onCleared
//   }
//
//   @Composable func SearchScreen() {
//       let vm = viewModel { SearchViewModel() }           // survives recomposition and screen rotation;
//       …                                                  // cleared when its owner (screen, entry) goes away
//   }

/// Compose's ViewModel: state and work that outlive a composable's recompositions, scoped to a
/// `ViewModelStoreOwner` (the host view, or a navigation entry). `onCleared` runs when the owner is
/// destroyed; `viewModelScope` jobs are cancelled then.
open class ViewModel {
    private var closeables: [String: () -> Void] = [:]
    private var anonymousCloseables: [() -> Void] = []
    private var cleared = false

    public init() {}

    /// Tasks tied to this ViewModel (Kotlin's `viewModelScope`), cancelled in `clear()`.
    public private(set) lazy var viewModelScope = TaskScope()

    /// Called once when the ViewModel is cleared. Override to release resources.
    open func onCleared() {}

    /// Runs `close` when the ViewModel is cleared (Kotlin's `addCloseable`).
    public func addCloseable(_ key: String? = nil, _ close: @escaping () -> Void) {
        if cleared { close(); return }
        if let key { closeables.updateValue(close, forKey: key)?() } else { anonymousCloseables.append(close) }   // the replaced one is closed, as androidx
    }

    public var isCleared: Bool { cleared }

    final func clear() {
        guard !cleared else { return }
        cleared = true
        viewModelScope.onForgotten()   // cancels, and nothing starts in it any more
        for c in closeables.values { c() }
        for c in anonymousCloseables { c() }
        closeables.removeAll(); anonymousCloseables.removeAll()
        onCleared()
    }
}

/// Holds ViewModels by key. `clear()` clears every ViewModel in it.
public final class ViewModelStore {
    private var map: [String: ViewModel] = [:]
    public init() {}
    public func get(_ key: String) -> ViewModel? { map[key] }
    public func put(_ key: String, _ vm: ViewModel) {
        if let old = map[key], old !== vm { old.clear() }
        map[key] = vm
    }
    public var keys: Set<String> { Set(map.keys) }
    public func clear() {
        let all = map.values
        map.removeAll()
        for vm in all { vm.clear() }
    }
}

/// Anything that scopes ViewModels: ComposeView, a navigation entry.
public protocol ViewModelStoreOwner: AnyObject {
    var viewModelStore: ViewModelStore { get }
}

/// A plain owner (tests, custom hosts, navigation entries).
public final class SimpleViewModelStoreOwner: ViewModelStoreOwner {
    public let viewModelStore = ViewModelStore()
    public init() {}
}

/// The ViewModelStoreOwner of the calling composable (Compose's LocalViewModelStoreOwner).
/// ComposeView provides its own; `rememberViewModelStoreOwner()` scopes a subtree.
public let LocalViewModelStoreOwner = staticCompositionLocalOf { nil as ViewModelStoreOwner? }

/// Compose's `viewModel()`: the ViewModel of type `VM` (or `key`) in the current owner, created with
/// `factory` the first time. Same instance across recompositions and for every caller in that owner.
public func viewModel<VM: ViewModel>(_ type: VM.Type = VM.self, key: String? = nil,
                                     viewModelStoreOwner: ViewModelStoreOwner? = nil,
                                     factory: () -> VM) -> VM {
    guard let owner = viewModelStoreOwner ?? LocalViewModelStoreOwner.current else {
        preconditionFailure("viewModel() needs a ViewModelStoreOwner: host the content in a ComposeView " +
                            "or provide LocalViewModelStoreOwner")
    }
    let storeKey = "androidx.lifecycle.ViewModelProvider.DefaultKey:" + (key ?? String(reflecting: VM.self))
    if let existing = owner.viewModelStore.get(storeKey) {
        if let vm = existing as? VM { return vm }
        preconditionFailure("ViewModel for key \(storeKey) is \(Swift.type(of: existing)), not \(VM.self)")
    }
    let vm = factory()
    owner.viewModelStore.put(storeKey, vm)
    return vm
}

/// A ViewModelStoreOwner scoped to the call site: its ViewModels are cleared when the call leaves the
/// composition. Use it per navigation entry / page; provide it with `LocalViewModelStoreOwner`.
public func rememberViewModelStoreOwner(file: StaticString = #fileID, line: UInt = #line,
                                        column: UInt = #column) -> ViewModelStoreOwner {
    composer().rememberImpl(siteKey(file, line, column), keys: []) { ScopedViewModelStoreOwner() }
}

final class ScopedViewModelStoreOwner: ViewModelStoreOwner, RememberObserver {
    let viewModelStore = ViewModelStore()
    func onRemembered() {}
    func onForgotten() { viewModelStore.clear() }
    func onAbandoned() { viewModelStore.clear() }
}
