// Measures a recording of `MC_IPAD=glass-press` frame by frame: swift Tools/glass-press-frames.swift MOVIE > frames.csv
// For each of the six buttons: the width and height of its outline in pixels, and the brightness (0...255) of a strip above its label.
// The outline is the outermost sharp step of brightness; shadows are soft and don't count. Divide by the values at rest.
import AVFoundation

/// Brightness of the pixel at `x`, `y`.
func luma(_ p: UnsafePointer<UInt8>, _ row: Int, _ x: Int, _ y: Int) -> Int {
    let i = y * row + x * 4
    return (29 * Int(p[i]) + 150 * Int(p[i + 1]) + 77 * Int(p[i + 2])) >> 8
}

/// The first and last step of at least 3 levels along `values`.
func outline(_ values: [Int]) -> (first: Int, last: Int)? {
    let steps = values.indices.dropFirst().filter { abs(values[$0] - values[$0 - 1]) >= 3 }
    guard let first = steps.first, let last = steps.last else { return nil }
    return (first, last)
}

let asset = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1]))
guard let track = try await asset.loadTracks(withMediaType: .video).first else { fatalError("no video") }
let reader = try AVAssetReader(asset: asset)
let output = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
reader.add(output)
guard reader.startReading() else { fatalError("\(String(describing: reader.error))") }
print("seconds,row,side,width,height,mean,max")
while let sample = output.copyNextSampleBuffer() {
    guard let image = CMSampleBufferGetImageBuffer(sample) else { continue }
    let time = CMSampleBufferGetPresentationTimeStamp(sample).seconds
    CVPixelBufferLockBaseAddress(image, .readOnly)
    let w = CVPixelBufferGetWidth(image), h = CVPixelBufferGetHeight(image), row = CVPixelBufferGetBytesPerRow(image)
    let p = UnsafePointer(CVPixelBufferGetBaseAddress(image)!.assumingMemoryBound(to: UInt8.self))
    for (name, fy) in [("glass", 0.3), ("prominent", 0.5), ("interactive", 0.7)] {
        for (side, fx) in [("native", 0.25), ("ours", 0.75)] {
            let cx = Int(Double(w) * fx), cy = Int(Double(h) * fy), rx = w * 22 / 100, ry = h * 8 / 100
            guard let across = outline((cx - rx ... cx + rx).map { luma(p, row, $0, cy) }) else { continue }
            let width = across.last - across.first
            // Up and down a quarter into the button, beside its label.
            let column = cx - rx + across.first + width / 8
            guard let down = outline((cy - ry ... cy + ry).map { luma(p, row, column, $0) }) else { continue }
            let height = down.last - down.first, strip = cy - ry + down.first + height * 15 / 100
            let light = (cx - width / 5 ... cx + width / 5).map { luma(p, row, $0, strip) }
            print("\(String(format: "%.4f", time)),\(name),\(side),\(width),\(height),\(light.reduce(0, +) / light.count),\(light.max()!)")
        }
    }
    CVPixelBufferUnlockBaseAddress(image, .readOnly)
}
