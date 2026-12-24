/// A struct whose copies can differ in a few values, as with a Kotlin data class:
///
///     struct SearchState: DataClass { var text = "", results: [String] = [] }
///     state.value = state.value.copy { $0.text = ""; $0.results = found }
///
/// Swift writes its `==`, so a composable that gets an equal one is skipped. `@Stable` and `@Immutable` aren't needed: a struct is a value,
/// nobody changes the one you hold. Every property has to be `Equatable`, which keeps closures and the like out of a state.
public protocol DataClass: Equatable {}

extension DataClass {
    /// A copy with what `change` sets changed; the original stays as it is. The changes are made in order, so a line sees the ones before it.
    public func copy(_ change: (inout Self) throws -> Void) rethrows -> Self {
        var next = self
        try change(&next)
        return next
    }
}

extension MutableState {
    /// Changes a few values of a struct in one write, so whoever reads it runs again once: `state.update { $0.text = "" }`.
    public func update(_ change: (inout T) throws -> Void) rethrows {
        var next = untrackedValue
        try change(&next)
        value = next
    }
}
