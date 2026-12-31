import UIKit
import SwiftMultiplatform
import SwiftMultiplatformCupertino

/// Scrolls the video grid at a steady speed and writes what each frame cost the main thread, then quits.
/// `MC_VIDEO_BENCH=<points per second>` turns it on; `MC_VIDEO_BENCH_OUT=<file>` takes the report;
/// `MC_VIDEO_BENCH_NATIVE=1` scrolls the same players in a plain UICollectionView instead (the yardstick).
@MainActor final class VideoScrollBench: NSObject {
    private static var running: VideoScrollBench?

    static func startIfAsked(_ host: UIViewController, _ compose: ComposeView) {
        let env = ProcessInfo.processInfo.environment
        guard running == nil, let speed = env["MC_VIDEO_BENCH"].flatMap(Double.init) else { return }
        let bench = VideoScrollBench(speed: speed)
        running = bench
        if env["MC_VIDEO_BENCH_NATIVE"] != nil {
            // The same area as the Compose grid, under its header row.
            let grid = NativeVideoGrid(columns: Int(env["MC_VIDEO_GRID_COLUMNS"] ?? "2") ?? 2)
            host.view.addSubview(grid)
            grid.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                grid.leadingAnchor.constraint(equalTo: compose.leadingAnchor), grid.trailingAnchor.constraint(equalTo: compose.trailingAnchor),
                grid.topAnchor.constraint(equalTo: compose.topAnchor, constant: 56), grid.bottomAnchor.constraint(equalTo: compose.bottomAnchor),
            ])
            compose.isHidden = true
            compose.disposeComposition()
            bench.native = grid
        } else {
            let record = compose.onFrame
            compose.onFrame = { [weak bench] t in record?(t); bench?.composeFrame(t) }
        }
        bench.compose = compose
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { bench.start() }
    }

    private let speed: Double
    private weak var native: NativeVideoGrid?
    private weak var compose: ComposeView?
    private var link: CADisplayLink?
    private var observer: CFRunLoopObserver?
    private var began: CFTimeInterval = 0, last: CFTimeInterval = 0, travelled = 0.0, direction = 1.0
    private var woke: CFTimeInterval = 0, busy = 0.0, measuring = false
    private var values: [String: [Double]] = [:]
    private var missed = 0, ticks = 0, presented = 0, blocked = 0, playersBefore = 0, interval = 0.0

    private init(speed: Double) { self.speed = speed }

    private func start() {
        // What the main thread does between waking and going back to sleep, Core Animation's commit included.
        observer = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity([.afterWaiting, .beforeWaiting]).rawValue, true, Int.max) { [weak self] _, activity in
            MainActor.assumeIsolated {
                guard let self else { return }
                if activity == .afterWaiting { self.woke = CACurrentMediaTime() }
                else if self.woke > 0 { self.busy += CACurrentMediaTime() - self.woke; self.woke = 0 }
            }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
        link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        link?.add(to: .main, forMode: .common)
        began = CACurrentMediaTime()
    }

    private func add(_ key: String, _ v: Double) { values[key, default: []].append(v) }

    fileprivate func composeFrame(_ t: FrameTimings) {
        guard measuring else { return }
        add("recompose", t.frameClockMs + t.recomposeMs); add("layout", t.layoutMs); add("record", t.recordMs)
        add("encode", t.encodeMs); add("commit", t.commitMs); add("drawableWait", t.drawableWaitMs); add("scheduleWait", t.scheduleWaitMs)
        if t.presented { presented += 1 }
        if t.gpuBlocked { blocked += 1 }
    }

    @objc private func tick(_ link: CADisplayLink) {
        let now = link.timestamp
        interval = link.targetTimestamp - link.timestamp
        let dt = last > 0 ? now - last : 0
        last = now
        if measuring {
            ticks += 1
            missed += max(0, Int((dt / max(interval, 0.001)).rounded()) - 1)
        }
        // Everything since the last tick, this wake's share included (ComposeView's own tick may have run in it already).
        let woken = CACurrentMediaTime()
        if woke > 0 { busy += woken - woke; woke = woken }
        if measuring { add("main", busy * 1000) }
        busy = 0
        let elapsed = CACurrentMediaTime() - began
        if !measuring, elapsed > 3 { measuring = true; playersBefore = VideoGridPool.created }
        if elapsed > 13 { finish(); return }
        let step = speed * min(dt, 0.05) * direction
        travelled += abs(step)
        if travelled >= 1000 { travelled = 0; direction = -direction }
        if let native {
            native.contentOffset.y += step
        } else {
            VideoGridPool.grid?.scrollBy(step)
        }
    }

    private func finish() {
        link?.invalidate()
        var out = "kind \(native == nil ? "compose" : "native") columns \(ProcessInfo.processInfo.environment["MC_VIDEO_GRID_COLUMNS"] ?? "2")\n"
        let size = compose?.bounds.size ?? .zero
        out += String(format: "view %.0fx%.0f scale %.1f refresh %.1f Hz\n", size.width, size.height, compose?.window?.screen.scale ?? 0, 1 / max(interval, 0.001))
        out += "ticks \(ticks) missed \(missed) presented \(presented) blocked \(blocked) playersMadeWhileScrolling \(VideoGridPool.created - playersBefore) playersMade \(VideoGridPool.created) live \(VideoGridPool.live.value)\n"
        for k in ["main", "recompose", "layout", "record", "encode", "commit", "drawableWait", "scheduleWait"] {
            guard let v = values[k]?.sorted(), !v.isEmpty else { continue }
            out += String(format: "%@ avg %.2f p50 %.2f p95 %.2f max %.2f\n", k, v.reduce(0, +) / Double(v.count), v[v.count / 2], v[v.count * 95 / 100], v.last!)
        }
        if let path = ProcessInfo.processInfo.environment["MC_VIDEO_BENCH_OUT"] { try? out.write(toFile: path, atomically: true, encoding: .utf8) }
        FileHandle.standardError.write(out.data(using: .utf8)!)
        exit(0)
    }
}

/// The yardstick: the same pooled player views in a collection view, with the same spacing, corners and badge.
private final class NativeVideoGrid: UICollectionView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    private let columns: Int

    private final class Cell: UICollectionViewCell {
        var player: GridPlayerView?
        let badge = UILabel()
        func show(_ index: Int) {
            let v = player ?? VideoGridPool.take()
            player = v
            v.frame = contentView.bounds
            v.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            contentView.addSubview(v)
            v.cell = index
            badge.text = "  #\(index)  "
            badge.font = .systemFont(ofSize: 12, weight: .semibold)
            badge.textColor = .white
            badge.backgroundColor = UIColor(white: 0, alpha: 0.55)
            badge.layer.cornerRadius = 9
            badge.clipsToBounds = true
            badge.sizeToFit()
            badge.frame = CGRect(x: contentView.bounds.width - badge.bounds.width - 8, y: 8, width: badge.bounds.width, height: 18)
            contentView.addSubview(badge)
        }
        func drop() {
            guard let v = player else { return }
            player = nil
            v.removeFromSuperview()
            v.cell = -1
            VideoGridPool.giveBack(v)
        }
    }

    init(columns: Int) {
        self.columns = columns
        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 12
        layout.minimumLineSpacing = 12
        layout.sectionInset = UIEdgeInsets(top: 0, left: 12, bottom: 40, right: 12)
        super.init(frame: .zero, collectionViewLayout: layout)
        VideoGridPool.open()
        backgroundColor = .systemGroupedBackground
        isPrefetchingEnabled = false          // else a cell can come back on screen without being asked for again
        register(Cell.self, forCellWithReuseIdentifier: "video")
        dataSource = self
        delegate = self
    }
    required init?(coder: NSCoder) { fatalError() }

    func collectionView(_ c: UICollectionView, numberOfItemsInSection section: Int) -> Int { 240 }     // enough that a 1000 pt leg never reaches the end
    func collectionView(_ c: UICollectionView, cellForItemAt path: IndexPath) -> UICollectionViewCell {
        let cell = c.dequeueReusableCell(withReuseIdentifier: "video", for: path) as! Cell
        cell.show(path.item)
        return cell
    }
    func collectionView(_ c: UICollectionView, didEndDisplaying cell: UICollectionViewCell, forItemAt path: IndexPath) { (cell as? Cell)?.drop() }
    func collectionView(_ c: UICollectionView, layout: UICollectionViewLayout, sizeForItemAt path: IndexPath) -> CGSize {
        let w = ((bounds.width - 24 - CGFloat(columns - 1) * 12) / CGFloat(columns)).rounded(.down)
        return CGSize(width: w, height: (w * 9 / 16).rounded())
    }
}
