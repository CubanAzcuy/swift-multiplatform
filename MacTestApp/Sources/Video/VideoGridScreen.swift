import UIKit
import AVFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

/// Many videos in a lazy grid (a feed or table of players). A cell plays while it is on screen, and hands its player on to the next
/// cell when it leaves: making one and attaching it takes 5-8 ms on the main thread, going on with one 0.04.
/// A player handed on just goes on playing: pausing, seeking and starting it again while the grid scrolls (some 20 hand-overs a
/// second with 4 columns) left the main thread waiting inside AVFoundation, for up to 250 ms. One no cell takes is paused a
/// second later.
/// (Not remembered in the cell: a cell the grid reuses forgets what it remembered, as in Compose.) The screen releases them all.
/// Compose draws over each video (index badge, progress ring) to show layering per cell.
/// `MC_VIDEO_GRID_COLUMNS=<n>` picks the column count.
/// A tap opens a cell: its picture grows into a page of its own and goes back into the cell, the same player in the same view in both.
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
        if screens > 0, free.count < 12 { v.video.retire(); free.append(v) } else { v.video.release() }
    }

    static var waiting: [(AVAsset) -> Void] = []
    /// The grid's scroll position, for VideoScrollBench.
    static weak var grid: LazyGridState?

    static func withAsset(_ f: @escaping (AVAsset) -> Void) {
        if let asset { f(asset); return }
        waiting.append(f)
        guard waiting.count == 1 else { return }
        DemoClip.make { item in
            guard let a = item?.asset else { waiting = []; print("video grid: clip generation failed"); return }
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
    /// Set while the player, handed back and taken by no cell yet, still runs.
    private var pause: DispatchWorkItem?

    init() { player.isMuted = true; VideoGridPool.created += 1 }

    /// `offset` is where a new player starts in the clip; one that has played before goes on from where it is.
    func play(from offset: Double) {
        self.offset = offset
        let running = pause != nil
        pause?.cancel()
        pause = nil
        if !playing { playing = true; VideoGridPool.live.value += 1 }
        if looper != nil { if !running { player.play() }; return }
        VideoGridPool.withAsset { [weak self] asset in
            guard let self, self.playing, self.looper == nil else { return }
            self.looper = AVPlayerLooper(player: self.player, templateItem: AVPlayerItem(asset: asset))
            self.player.seek(to: CMTime(seconds: self.offset, preferredTimescale: 600))
            self.player.play()
        }
    }

    /// No cell shows it now. It is paused only if none takes it soon.
    func retire() {
        guard playing else { return }
        playing = false
        VideoGridPool.live.value -= 1
        let work = DispatchWorkItem { [weak self] in self?.pause = nil; self?.player.pause() }
        pause = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: work)
    }

    func release() {
        retire()
        pause?.cancel()
        pause = nil
        player.pause()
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
        isUserInteractionEnabled = false          // the cell takes the tap
        playerLayer.videoGravity = .resizeAspectFill
        layer.cornerRadius = 12
        layer.masksToBounds = true
        playerLayer.player = video.player
    }
    required init?(coder: NSCoder) { fatalError() }
}

/// The picture of each cell, which goes from its cell to the open page and back.
private final class GridPictures {
    private var known: [Int: MovableContent<Int>] = [:]
    func of(_ i: Int) -> MovableContent<Int> {
        if let m = known[i] { return m }
        let m = movableContentOf { (index: Int) in GridPicture(index: index) }
        known[i] = m
        return m
    }
}

@Composable
func VideoGridScreen() {
    let env = ProcessInfo.processInfo.environment
    let columns = remember { mutableStateOf(Int(env["MC_VIDEO_GRID_COLUMNS"] ?? "2") ?? 2) }
    let colors = LocalColorScheme.current
    let grid = rememberLazyGridState()
    let pictures = remember { GridPictures() }, open = rememberSaveable { mutableStateOf(-1) }
    let last = rememberSaveable { mutableStateOf(-1) }      // what the page shows while it leaves
    SideEffect { VideoGridPool.grid = grid }
    DisposableEffect("players") { VideoGridPool.open(); return { VideoGridPool.close() } }
    SharedTransitionLayout(Modifier.fillMaxSize()) { shared in
        Column(Modifier.fillMaxSize().background(colors.groupedBackground)) {
            Row(Modifier.fillMaxWidth().padding(horizontal: 16, vertical: 12), spacing: 12, verticalAlignment: .center) {
                Text("Video grid", size: 22, fontWeight: .bold)
                LivePlayersLabel()
                Spacer(Modifier.weight(1))
                SegmentedControl(selection: Binding(get: { columns.value - 1 }, set: { columns.value = $0 + 1 }),
                                 segments: ["1", "2", "3", "4"], modifier: Modifier.width(200))
            }
            LazyVerticalGrid(columns: .fixed(columns.value), Modifier.fillMaxSize().testTag("grid"), state: grid,
                             contentPadding: EdgeInsets(left: 12, top: 0, right: 12, bottom: 40),
                             verticalArrangement: .spacedBy(12), horizontalArrangement: .spacedBy(12)) { scope in
                scope.items(count: 240, key: { $0 }) { i in
                    VideoCell(index: i, pictures: pictures, open: open, scope: shared) { last.value = i; open.value = i }
                }
            }
        }
        AnimatedVisibility(open.value >= 0, modifier: Modifier.fillMaxSize(), enter: fadeIn(), exit: fadeOut()) { visibility in
            if last.value >= 0 { VideoPage(index: last.value, pictures: pictures, open: open, scope: shared, visibility: visibility) }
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
private func GridPicture(index: Int) {
    UIKitView(factory: { VideoGridPool.take() }, modifier: Modifier.fillMaxSize(), update: { (v: GridPlayerView) in v.cell = index },
              onRelease: { v in v.cell = -1; VideoGridPool.giveBack(v) },
              properties: UIKitInteropProperties(placedAsOverlay: false))
}

@Composable
private func VideoCell(index: Int, pictures: GridPictures, open: MutableState<Int>, scope: SharedTransitionScope, onOpen: @escaping () -> Void) {
    let isHere = open.value != index
    Box(Modifier.fillMaxWidth().aspectRatio(16.0 / 9.0).testTag("cell-\(index)").clickable { onOpen() }) {
        Box(Modifier.sharedElementWithCallerManagedVisibility(scope.rememberSharedContentState(key: index), visible: isHere).fillMaxSize()) {
            if isHere { pictures.of(index)(index) }
        }
        // Compose above the native video layer.
        Text("#\(index)", modifier: Modifier.align(.topEnd).padding(8)
                .background(Color(0, 0, 0, 0.55), shape: .rounded(percent: 50)).padding(horizontal: 8, vertical: 3),
             size: 12, fontWeight: .semiBold, color: Color(1, 1, 1))
    }
}

/// The page of one video: the picture that was in the cell. What is beside it fades.
@Composable
private func VideoPage(index: Int, pictures: GridPictures, open: MutableState<Int>, scope: SharedTransitionScope, visibility: AnimatedVisibilityScope) {
    Column(Modifier.fillMaxSize().background(LocalColorScheme.current.groupedBackground).testTag("open video"), spacing: 16) {
        Box(Modifier.sharedElement(scope.rememberSharedContentState(key: index), animatedVisibilityScope: visibility).fillMaxWidth().aspectRatio(16.0 / 9.0)) {
            if open.value == index { pictures.of(index)(index) }
        }
        Row(Modifier.fillMaxWidth().padding(horizontal: 16), spacing: 12, verticalAlignment: .center) {
            Text("Video \(index)", size: 22, fontWeight: .bold)
            Spacer(Modifier.weight(1))
            Button("Back to the grid") { open.value = -1 }
        }
    }
}
