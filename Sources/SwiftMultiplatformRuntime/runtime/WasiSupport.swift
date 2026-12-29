#if os(WASI)
// WebAssembly has no Dispatch. SwiftMultiplatformFoundation has the few names of it the runtime uses; this brings them to
// the files that import Foundation only.
@_exported import SwiftMultiplatformFoundation
#endif
