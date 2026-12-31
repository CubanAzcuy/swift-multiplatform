#if !(os(Android) || os(Linux))
/// Android reads its translated resources here; elsewhere the label is as written.
package func composeString(_ name: String, _ english: String) -> String { english }
#endif
