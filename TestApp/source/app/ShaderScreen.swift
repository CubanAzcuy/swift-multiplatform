import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// What a shader of the app's own, perspective and the GPU's mesh draw. Every case says what is right.
@Composable
public func ShaderScreen() {
    let halves = remember { RuntimeShader(agsl: """
        uniform float edge;
        half4 main(float2 p) { return p.x < edge ? half4(1, 0, 0, 1) : half4(0, 0, 1, 1); }
        """) }
    let wave = remember { RuntimeShader(agsl: """
        uniform shader content;
        half4 main(float2 p) { return content.eval(float2(p.x + 12 * sin(p.y / 9), p.y)); }
        """) }
    let mask = remember { RuntimeShader(agsl: """
        half4 main(float2 p) { return half4(0, 0, 0, clamp(p.x / 700, 0, 1)); }
        """) }
    let blue = remember { mutableStateOf(false) }
    halves.setFloatUniform("edge", blue.value ? 100 : 200)          // the text and the paint below
    let mesh = remember { MeshGradientPainter(rows: 1, columns: 1) { m in
        m.setVertex(row: 0, column: 0, position: CGPoint(x: 0, y: 0), color: Color(1, 0, 0))
        m.setVertex(row: 0, column: 1, position: CGPoint(x: 1, y: 0), color: Color(1, 1, 0))
        m.setVertex(row: 1, column: 0, position: CGPoint(x: 0, y: 1), color: Color(0, 0, 1))
        m.setVertex(row: 1, column: 1, position: CGPoint(x: 1, y: 1), color: Color(0, 1, 0))
    } }
    MaterialTheme {
        Surface(Modifier.empty.fillMaxSize()) {
            Column(Modifier.empty.padding(12), spacing: 6) {
                SwiftMultiplatformMaterial3.Text("1. Red up to 200 pixels, then blue; tapped: up to 100")
                Box(Modifier.empty.fillMaxWidth().height(40).clickable { blue.value.toggle() }.drawBehind { d in
                    halves.setFloatUniform("edge", blue.value ? 100 : 200)          // read where it is drawn, so a tap draws again
                    d.drawRect(ShaderBrush(halves))
                })
                SwiftMultiplatformMaterial3.Text("2. Words: red to blue at 200 pixels, then a gradient of green to violet, then plain")
                BasicText(buildAnnotatedString { b in
                    b.withStyle(SpanStyle(brush: ShaderBrush(halves))) { $0.append("Shader words ") }
                    b.withStyle(SpanStyle(brush: .horizontalGradient([Color(0xFF00C853), Color(0xFFAA00FF)]))) { $0.append("Gradient words") }
                    b.append(" plain")
                }, style: TextStyle(fontSize: 22.sp))
                SwiftMultiplatformMaterial3.Text("3. Left: a mesh of triangles, red then blue. Right: four colours, red yellow blue green")
                Row(spacing: 12) {
                    Box(Modifier.empty.size(120, 70).drawBehind { s in
                        s.drawIntoCanvas { c in
                            let paint = Paint(); paint.shader = ShaderBrush(halves)
                            let w = Float(s.size.width), h = Float(s.size.height)
                            let at: [Float] = [0, 0, w, 0, 0, h, w, h]
                            c.drawVertices(Vertices(vertexMode: .TriangleStrip, positions: at, textureCoordinates: at, colors: [Int32](repeating: -1, count: 4), indices: []), .dst, paint)
                        }
                    })
                    Box(Modifier.empty.size(120, 70).drawBehind { s in mesh.draw(s, size: s.size) })
                }
                SwiftMultiplatformMaterial3.Text("4. Wavy words")
                SwiftMultiplatformMaterial3.Text("These words are in a wave", modifier: Modifier.empty.padding(8).graphicsLayer { $0.renderEffect = .createRuntimeShaderEffect(wave, "content") })
                SwiftMultiplatformMaterial3.Text("5. Stripes: sharp at the left, blurred to the right")
                Box(Modifier.empty.fillMaxWidth().height(40).blur(.shader(maxRadius: 16) { _, _ in ShaderBrush(mask) }).drawBehind { s in
                    for i in 0..<60 { s.drawRect(Color(0, 0, 0), topLeft: CGPoint(x: CGFloat(i) * 12, y: 0), size: CGSize(width: 5, height: s.size.height)) }
                })
                SwiftMultiplatformMaterial3.Text("6. The red square narrows to the right and is cut at the bottom; the blue one is square")
                Box(Modifier.empty.size(200, 90).drawBehind { s in
                    var m = Matrix()
                    m[0, 3] = 0.01
                    s.drawIntoCanvas { c in
                        c.save()
                        c.clipRect(left: 0, top: 0, right: 200, bottom: 80)
                        c.concat(m)
                        let p = Paint(); p.color = Color(1, 0, 0)
                        c.drawRect(CGRect(x: 0, y: 0, width: 100, height: 100), p)
                        c.restore()
                        let q = Paint(); q.color = Color(0, 0, 1)
                        c.drawRect(CGRect(x: 150, y: 60, width: 20, height: 20), q)
                    }
                })
            }
        }
    }
}
