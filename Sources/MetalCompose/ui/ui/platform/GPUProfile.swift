#if canImport(UIKit)
import Metal

/// Debug tool (`MC_GPUPROF=1`): GPU time per kind of render pass, from the GPU's own clock, printed every 120 frames.
/// Passes overlap a little on a tile-based GPU, so the parts add up to slightly more than the frame.
final class GPUProfile {
    enum Kind: Int, CaseIterable { case main, copy, blur }
    private let set: MTLCounterSet, device: MTLDevice
    private var buffer: MTLCounterSampleBuffer?, next = 0
    private final class Totals: @unchecked Sendable {
        let lock = NSLock()
        var ms = [Double](repeating: 0, count: Kind.allCases.count), passes = [Int](repeating: 0, count: Kind.allCases.count), whole = 0.0, frames = 0
    }
    private let totals = Totals()

    init?(_ device: MTLDevice) {
        guard ProcessInfo.processInfo.environment["MC_GPUPROF"] != nil, device.supportsCounterSampling(.atStageBoundary),
              let s = device.counterSets?.first(where: { $0.name == MTLCommonCounterSet.timestamp.rawValue }) else { return nil }
        set = s; self.device = device
    }

    /// Before the first pass of a frame.
    func begin(_ cb: MTLCommandBuffer) {
        let d = MTLCounterSampleBufferDescriptor()
        d.counterSet = set; d.storageMode = .shared; d.sampleCount = 256
        buffer = try? device.makeCounterSampleBuffer(descriptor: d)
        next = 0
        guard let b = buffer else { return }
        let totals = totals
        cb.addCompletedHandler { c in
            totals.lock.lock(); defer { totals.lock.unlock() }
            guard let data = try? b.resolveCounterRange(0..<256) else { return }
            data.withUnsafeBytes { raw in
                let t = raw.bindMemory(to: MTLCounterResultTimestamp.self)
                for i in 0..<128 {
                    let from = t[2 * i].timestamp, to = t[2 * i + 1].timestamp
                    guard from != 0, from != MTLCounterErrorValue, to != MTLCounterErrorValue, to > from else { continue }
                    let kind = i % Kind.allCases.count
                    totals.ms[kind] += Double(to - from) / 1e6; totals.passes[kind] += 1
                }
            }
            totals.whole += (c.gpuEndTime - c.gpuStartTime) * 1000; totals.frames += 1
            guard totals.frames == 120 else { return }
            let line = Kind.allCases.map { String(format: "%@ %.2f ms in %.1f passes", "\($0)", totals.ms[$0.rawValue] / 120, Double(totals.passes[$0.rawValue]) / 120) }
            FileHandle.standardError.write(Data(String(format: "gpu: frame %.2f ms: %@\n", totals.whole / 120, line.joined(separator: ", ")).utf8))
            totals.ms = totals.ms.map { _ in 0 }; totals.passes = totals.passes.map { _ in 0 }; totals.whole = 0; totals.frames = 0
        }
    }
    func attach(_ pass: MTLRenderPassDescriptor, _ kind: Kind) {
        // Slot i belongs to kind i % 3, so the completion handler needs nothing but the buffer.
        var i = next
        while i % Kind.allCases.count != kind.rawValue { i += 1 }
        next = i + 1
        guard let buffer, i < 128, let a = pass.sampleBufferAttachments[0] else { return }
        a.sampleBuffer = buffer
        a.startOfVertexSampleIndex = MTLCounterDontSample; a.endOfVertexSampleIndex = MTLCounterDontSample
        a.startOfFragmentSampleIndex = 2 * i; a.endOfFragmentSampleIndex = 2 * i + 1
    }
}
#endif
