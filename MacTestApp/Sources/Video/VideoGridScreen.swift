import UIKit
import AVFoundation
import MetalCompose

/// Many videos in a lazy grid (a feed or table of players). A cell plays while it is on screen, and hands its player on to the next
/// cell when it leaves: making one and attaching it takes 5-8 ms on the main thread, going on with one 0.04.
/// (Not remembered in the cell: a cell the grid reuses forgets what it remembered, as in Compose.) The screen releases them all.
/// Compose draws over each video (index badge, progress ring) to show layering per cell.
/// `MC_VIDEO_GRID_COLUMNS=<n>` picks the column count.
enum VideoGridPool {
    /// Players playing right now (read by the header and by VideoGridTests).
    static let live = mutableStateOf(0)
    static var created = 0
    /// Shared generated asset: every cell gets its own AVPlayerItem of it.
    static var asset: AVAsset?
    /// Views with their players, stopped, for the next cells.
    private static var free: [GridPlayerView] = []
    private static var screens = 0

    static func open() { screens += 1 }
    static func close() { screens -= 1; if screens == 0 { free.forEach { $0.video.release() }; free = [] } }
    static func take() -> GridPlayerView { free.popLast() ?? GridPlayerView() }
    static func giveBack(_ v: GridPlayerView) {
        if screens > 0, free.count < 12 { v.video.stop(); free.append(v) } else { v.video.release() }
    }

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

/// One view's player.
final class GridPlayer {
    let player = AVQueuePlayer()
    private var looper: AVPlayerLooper?
    private var playing = false, offset = 0.0

    init() { player.isMuted = true; VideoGridPool.created += 1 }

    func play(from offset: Double) {
        self.offset = offset
        if !playing { playing = true; VideoGridPool.live.value += 1 }
        if looper != nil { start(); return }
        VideoGridPool.withAsset { [weak self] asset in
            guard let self, self.playing else { return }
            if self.looper == nil { self.looper = AVPlayerLooper(player: self.player, templateItem: AVPlayerItem(asset: asset)) }
            self.start()
        }
    }

    private func start() {
        player.seek(to: CMTime(seconds: offset, preferredTimescale: 600))
        player.play()
    }

    func stop() {
        guard playing else { return }
        playing = false
        player.pause()
        VideoGridPool.live.value -= 1
    }

    func release() {
        stop()
        looper?.disableLooping()
        looper = nil
        player.removeAllItems()
    }
}

final class GridPlayerView: UIView {
    let video = GridPlayer()
    /// The cell it plays for.
    var cell = -1 { didSet { if cell != oldValue, cell >= 0 { video.play(from: Double(cell % 8)) } } }
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        playerLayer.videoGravity = .resizeAspectFill
        layer.cornerRadius = 12
        layer.masksToBounds = true
        playerLayer.player = video.player
    }
    required init?(coder: NSCoder) { fatalError() }
}

@Composable
func VideoGridScreen() {
    let env = ProcessInfo.processInfo.environment
    let columns = remember { mutableStateOf(Int(env["MC_VIDEO_GRID_COLUMNS"] ?? "2") ?? 2) }
    let colors = LocalColorScheme.current
    DisposableEffect("players") { VideoGridPool.open(); return { VideoGridPool.close() } }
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

@Composable
func VideoCell(index: Int) {
    Box(Modifier.fillMaxWidth().aspectRatio(16.0 / 9.0).testTag("cell-\(index)")) {
        UIKitView(factory: { VideoGridPool.take() }, modifier: Modifier.fillMaxSize(), update: { (v: GridPlayerView) in v.cell = index },
                  onRelease: { v in v.cell = -1; VideoGridPool.giveBack(v) },
                  properties: UIKitInteropProperties(placedAsOverlay: false))
        // Compose above the native video layer.
        Text("#\(index)", modifier: Modifier.align(.topEnd).padding(8)
                .background(Color(0, 0, 0, 0.55), shape: .rounded(percent: 50)).padding(horizontal: 8, vertical: 3),
             size: 12, fontWeight: .semiBold, color: Color(1, 1, 1))
    }
}
