import UIKit
import AVFoundation
import MetalCompose

/// Many videos in a lazy grid (a feed or table of players): every cell owns an AVQueuePlayer + looper while
/// it is composed, plays muted, and releases the player when the lazy grid disposes or recycles the cell.
/// Compose draws over each video (index badge, progress ring) to show layering per cell.
/// `MC_VIDEO_GRID_COLUMNS=<n>` picks the column count.
enum VideoGridPool {
    /// Players alive right now (read by the header and by VideoGridTests).
    static let live = mutableStateOf(0)
    static var created = 0
    /// Shared generated asset: every cell gets its own AVPlayerItem of it.
    static var asset: AVAsset?
    static var waiting: [(AVAsset) -> Void] = []

    static func withAsset(_ f: @escaping (AVAsset) -> Void) {
        if let asset { f(asset); return }
        waiting.append(f)
        guard waiting.count == 1 else { return }
        DemoClip.make { item in
            guard let a = item?.asset else { return }
            asset = a
            let w = waiting; waiting = []
            w.forEach { $0(a) }
        }
    }
}

/// One cell's player: created on enter, torn down on dispose.
final class GridPlayer {
    let player = AVQueuePlayer()
    private var looper: AVPlayerLooper?
    private var alive = true

    init(offset: Double) {
        player.isMuted = true
        VideoGridPool.live.value += 1
        VideoGridPool.created += 1
        VideoGridPool.withAsset { [weak self] asset in
            guard let self, self.alive else { return }
            let item = AVPlayerItem(asset: asset)
            self.looper = AVPlayerLooper(player: self.player, templateItem: item)
            self.player.seek(to: CMTime(seconds: offset, preferredTimescale: 600))
            self.player.play()
        }
    }

    func release() {
        guard alive else { return }
        alive = false
        player.pause()
        looper?.disableLooping()
        looper = nil
        player.removeAllItems()
        VideoGridPool.live.value -= 1
    }
}

final class GridPlayerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        playerLayer.videoGravity = .resizeAspectFill
        layer.cornerRadius = 12
        layer.masksToBounds = true
    }
    required init?(coder: NSCoder) { fatalError() }
}

@Composable
func VideoGridScreen() {
    let env = ProcessInfo.processInfo.environment
    let columns = remember { mutableStateOf(Int(env["MC_VIDEO_GRID_COLUMNS"] ?? "2") ?? 2) }
    let colors = LocalColorScheme.current
    Column(Modifier.fillMaxSize().background(colors.groupedBackground)) {
        Row(Modifier.fillMaxWidth().padding(horizontal: 16, vertical: 12), spacing: 12, verticalAlignment: .center) {
            Text("Video grid", size: 22, fontWeight: .bold)
            LivePlayersLabel()
            Spacer(Modifier.weight(1))
            SegmentedControl(selection: Binding(get: { columns.value - 1 }, set: { columns.value = $0 + 1 }),
                             segments: ["1", "2", "3", "4"], modifier: Modifier.width(200))
        }
        LazyVerticalGrid(columns: .fixed(columns.value), Modifier.fillMaxSize().testTag("grid"),
                         contentPadding: EdgeInsets(left: 12, top: 0, right: 12, bottom: 40),
                         verticalArrangement: .spacedBy(12), horizontalArrangement: .spacedBy(12)) { scope in
            scope.items(count: 60, key: { $0 }) { i in
                VideoCell(index: i)
            }
        }
    }
}

/// Reads the live count in its own scope: cells entering and leaving change it, and only this label
/// should recompose (read in the screen body, it re-ran the screen and every visible cell on each scroll).
@Composable
func LivePlayersLabel() {
    Text("\(VideoGridPool.live.value) players live", modifier: Modifier.testTag("live"),
         color: LocalColorScheme.current.secondaryLabel)
}

/// Holds the cell's native view and player outside snapshot state: attaching a player is UIKit work, not UI
/// state, so it must not cost a recomposition per cell.
final class VideoCellBinding {
    var view: GridPlayerView?
    var player: GridPlayer?
    func attach() { if let v = view, v.playerLayer.player !== player?.player { v.playerLayer.player = player?.player } }
}

@Composable
func VideoCell(index: Int) {
    // The player lives exactly as long as the effect: created on enter (or when a reused cell gets a new
    // index), released on dispose. Never `remember` it alone: lazy reuse keeps remembered values.
    let binding = remember { VideoCellBinding() }
    DisposableEffect(index) {
        let p = GridPlayer(offset: Double(index % 8))
        binding.player = p
        binding.attach()
        return {
            p.release()
            if binding.player === p { binding.player = nil; binding.attach() }
        }
    }
    Box(Modifier.fillMaxWidth().aspectRatio(16.0 / 9.0).testTag("cell-\(index)")) {
        UIKitView(factory: { () -> GridPlayerView in let v = GridPlayerView(); binding.view = v; binding.attach(); return v },
                  modifier: Modifier.fillMaxSize(),
                  update: { v in binding.view = v; binding.attach() },
                  onRelease: { v in v.playerLayer.player = nil; if binding.view === v { binding.view = nil } },
                  properties: UIKitInteropProperties(placedAsOverlay: false))
        // Compose above the native video layer.
        Text("#\(index)", modifier: Modifier.align(.topEnd).padding(8)
                .background(Color(0, 0, 0, 0.55), shape: .rounded(percent: 50)).padding(horizontal: 8, vertical: 3),
             size: 12, fontWeight: .semiBold, color: Color(1, 1, 1))
    }
}
