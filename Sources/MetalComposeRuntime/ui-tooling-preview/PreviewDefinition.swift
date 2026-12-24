/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */

/// A preview function as `@Preview` wrote it down: `__preview_<function name>()` returns one. `PreviewHost` draws it.
public struct PreviewDefinition {
    /// The preview function's name.
    public let function: String
    /// Where the function is: the source file's path on the machine that built it, and the line.
    public let file: String
    public let line: Int
    /// One per preview the attributes ask for, in the order they were written.
    public let previews: [PreviewSettings]
    private let source: Source

    public init(function: String, file: String, line: Int, previews: [PreviewSettings], content: @escaping () -> Void) {
        self.function = function; self.file = file; self.line = line; self.previews = previews
        source = Source { (1, { _ in content() }, { _ in nil }) }
    }

    /// A function with one parameter: `content` is called with each of the provider's first `limit` values.
    public init<P: PreviewParameterProvider>(function: String, file: String, line: Int, previews: [PreviewSettings], provider: P.Type,
                                             limit: Int = .max, content: @escaping (P.Values.Element) -> Void) {
        self.function = function; self.file = file; self.line = line; self.previews = previews
        source = Source {
            let provider = P()
            let values = Array(provider.values.lazy.prefix(max(0, limit)))
            return (values.count, { content(values[$0]) }, { provider.getDisplayName($0) })
        }
    }

    /// How many previews the sample data gives for each of `previews`: 1 without a provider. Reads the provider the first time.
    public var parameterCount: Int { source.loaded.count }

    /// The provider's name for a value, or nil.
    public func parameterName(_ index: Int) -> String? {
        guard index >= 0, index < source.loaded.count, let name = source.loaded.name(index), !name.isEmpty else { return nil }
        return name
    }

    /// Calls the preview function, inside a composition. Nothing for an index without a value.
    public func content(_ parameterIndex: Int = 0) {
        guard parameterIndex >= 0, parameterIndex < source.loaded.count else { return }
        source.loaded.content(parameterIndex)
    }

    private final class Source {
        typealias Loaded = (count: Int, content: (Int) -> Void, name: (Int) -> String?)
        private let load: () -> Loaded
        lazy var loaded: Loaded = load()
        init(_ load: @escaping () -> Loaded) { self.load = load }
    }
}
