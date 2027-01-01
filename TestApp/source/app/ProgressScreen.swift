import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// Progress bars and circles, plain and wavy, the loading indicator, and Material's shapes.
@Composable
func ProgressScreen() {
    let value = rememberSaveable { mutableStateOf(Float(0.4)) }, shape = rememberSaveable { mutableStateOf(0) }
    let p = animateFloatState(value.value, animationSpec: WavyProgressIndicatorDefaults.ProgressAnimationSpec)
    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal: pagePadding, vertical: 8), spacing: 14) {
        SwiftMultiplatformMaterial3.Text("Progress: move the slider. The wave flattens near both ends")
        SwiftMultiplatformMaterial3.Slider(value: value.value, onValueChange: { value.value = $0 })
        LinearProgressIndicator(progress: { p.value }, modifier: Modifier.empty.fillMaxWidth())
        LinearWavyProgressIndicator(progress: { p.value }, modifier: Modifier.empty.fillMaxWidth())
        Row(spacing: 24) {
            CircularProgressIndicator(progress: { p.value })
            CircularWavyProgressIndicator(progress: { p.value })
            LoadingIndicator(progress: { p.value })
            ContainedLoadingIndicator(progress: { p.value })
        }
        SwiftMultiplatformMaterial3.Text("Busy, with no known end")
        LinearProgressIndicator(modifier: Modifier.empty.fillMaxWidth())
        LinearWavyProgressIndicator(modifier: Modifier.empty.fillMaxWidth())
        Row(spacing: 24) {
            CircularProgressIndicator()
            CircularWavyProgressIndicator()
            LoadingIndicator()
            ContainedLoadingIndicator()
        }
        SwiftMultiplatformMaterial3.Text("Material's 35 shapes: tap one, the big one changes into it")
        Morphing(materialShapes[shape.value].1)
        SwiftMultiplatformMaterial3.Text(materialShapes[shape.value].0)
        FlowRow(horizontalArrangement: .spacedBy(10)) {
            for (i, s) in materialShapes.enumerated() {
                key(i) {
                    Box(Modifier.empty.padding(vertical: 5).size(44).clip(s.1.toShape()).background(MaterialThemeValues.colorScheme.secondaryContainer)
                        .clickable(onClickLabel: s.0) { shape.value = i })
                }
            }
        }
    }
}

@Composable
private func Morphing(_ to: RoundedPolygon) {
    let ends = remember { mutableStateOf((from: to, to: to)) }, progress = remember { Animatable(Float(1)) }
    let morph = remember(ObjectIdentifier(ends.value.from), ObjectIdentifier(ends.value.to)) { Morph(ends.value.from, ends.value.to) }
    LaunchedEffect(ObjectIdentifier(to)) { _ in
        if ends.value.to === to { return }
        ends.value = (from: ends.value.to, to: to); progress.snapTo(0)
        await progress.animateTo(1, animationSpec: .spring(dampingRatio: 0.6, stiffness: 200))
    }
    let color = MaterialThemeValues.colorScheme.primary
    Canvas(Modifier.empty.size(120)) { d in
        let path = morph.toPath(progress: progress.value)
        path.transform(CGAffineTransform(scaleX: d.size.width, y: d.size.height))
        d.drawPath(path, color: color)
    }
}

private let materialShapes: [(String, RoundedPolygon)] = [
    ("Circle", MaterialShapes.Circle), ("Square", MaterialShapes.Square), ("Slanted", MaterialShapes.Slanted), ("Arch", MaterialShapes.Arch),
    ("Fan", MaterialShapes.Fan), ("Arrow", MaterialShapes.Arrow), ("SemiCircle", MaterialShapes.SemiCircle), ("Oval", MaterialShapes.Oval),
    ("Pill", MaterialShapes.Pill), ("Triangle", MaterialShapes.Triangle), ("Diamond", MaterialShapes.Diamond), ("ClamShell", MaterialShapes.ClamShell),
    ("Pentagon", MaterialShapes.Pentagon), ("Gem", MaterialShapes.Gem), ("Sunny", MaterialShapes.Sunny), ("VerySunny", MaterialShapes.VerySunny),
    ("Cookie4Sided", MaterialShapes.Cookie4Sided), ("Cookie6Sided", MaterialShapes.Cookie6Sided), ("Cookie7Sided", MaterialShapes.Cookie7Sided), ("Cookie9Sided", MaterialShapes.Cookie9Sided),
    ("Cookie12Sided", MaterialShapes.Cookie12Sided), ("Ghostish", MaterialShapes.Ghostish), ("Clover4Leaf", MaterialShapes.Clover4Leaf), ("Clover8Leaf", MaterialShapes.Clover8Leaf),
    ("Burst", MaterialShapes.Burst), ("SoftBurst", MaterialShapes.SoftBurst), ("Boom", MaterialShapes.Boom), ("SoftBoom", MaterialShapes.SoftBoom),
    ("Flower", MaterialShapes.Flower), ("Puffy", MaterialShapes.Puffy), ("PuffyDiamond", MaterialShapes.PuffyDiamond), ("PixelCircle", MaterialShapes.PixelCircle),
    ("PixelTriangle", MaterialShapes.PixelTriangle), ("Bun", MaterialShapes.Bun), ("Heart", MaterialShapes.Heart)]
