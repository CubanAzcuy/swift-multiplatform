/// What the tool writes into the host's folder, `request-<id>.json`. The host answers with `response-<id>.json`.
/// `Host/Host.swift` has the same two types: the host is built by itself, without this package.
public struct Request: Codable, Equatable {
    public var id: String
    /// The source file the library was made from. Previews are kept per source file.
    public var source: String
    public var library: String
    public var symbol: String
    public var out: String
    /// Start over instead of keeping what `remember` holds.
    public var reset: Bool
    public var width, height: Double

    public init(id: String, source: String, library: String, symbol: String, out: String, reset: Bool, width: Double, height: Double) {
        self.id = id; self.source = source; self.library = library; self.symbol = symbol; self.out = out; self.reset = reset
        self.width = width; self.height = height
    }
}

public struct Response: Codable, Equatable {
    public struct Picture: Codable, Equatable {
        public var function, name, png: String
        public var width, height: Int
    }
    public var id: String
    public var error: String?
    public var pictures: [Picture]
    public var loadMs, drawMs: Double
}
