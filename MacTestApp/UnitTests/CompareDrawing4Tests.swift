import XCTest
@testable import SwiftMultiplatform

/// Drawing beside Compose 1.13.1, fourth round: RuntimeShader's two sources, Canvas.concat with perspective, shapes.
@MainActor
final class CompareDrawing4Tests: XCTestCase {
    private func run(_ content: @escaping () -> Void, _ check: (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent { Box(Modifier.empty.fillMaxSize().background(.white).testTag("all")) { content() } }
            try check(t)
        }
    }
    /// Red, green and blue of the node's picture, in points.
    private func pixels(_ t: ComposeUiTest) throws -> (CGFloat, CGFloat) -> [Int] {
        let image = try XCTUnwrap(t.onNodeWithTag("all").captureToImage().cgImage), w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let c = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        c.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let scale = CGFloat(w) / 200
        return { x, y in let i = (Int(y * scale) * w + Int(x * scale)) * 4; return (0..<3).map { Int(data[i + $0]) } }
    }
    private func close(_ a: [Int], _ b: [Int], _ by: Int = 6, _ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(zip(a, b).allSatisfy { abs($0 - $1) <= by }, "\(a) is not \(b) \(message)", file: file, line: line)
    }

    // RuntimeShader: the AGSL beside the Metal source changes nothing on Apple.
    func testAShaderWithBothSourcesDrawsWithMetal() throws {
        let shader = RuntimeShader("""
            struct Uniforms { float4 ink; float flags[2]; int on; };
            float4 effect(float2 p, Content content, constant Uniforms& u) { return u.on == 1 ? u.ink * u.flags[0] : float4(0); }
            """, agsl: """
            layout(color) uniform half4 ink; uniform float flags[2]; uniform int on; uniform shader extra;
            half4 main(float2 p) { return on == 1 ? ink * flags[0] : half4(0); }
            """)
        XCTAssertNotNil(shader.agsl)
        XCTAssertTrue(RuntimeShader.isSupported)
        shader.setColorUniform("ink", Color(0, 0, 1))
        shader.setFloatUniform("flags", [1, 0])
        shader.setIntUniform("on", [1])
        shader.setInputShader("extra", .solid(Color(1, 0, 0)))       // only AGSL has it
        shader.setFloatUniform("onlyOnAndroid", 1)                   // and this
        try run({ Box(Modifier.size(200, 200).drawBehind { $0.drawRect(ShaderBrush(shader), size: CGSize(width: 100, height: 100)) }) {} }) { t in
            let p = try pixels(t)
            close(p(50, 50), [0, 0, 255]); close(p(150, 50), [255, 255, 255])
        }
    }

    func testARenderEffectTellsWhenItsShadersUniformsChange() {
        let shader = RuntimeShader("struct Uniforms { float a; }; float4 effect(float2 p, Content c, constant Uniforms& u) { return c.eval(p); }")
        let effect = RenderEffect.createChainEffect(.createRuntimeShaderEffect(shader, "content"), BlurEffect(2, 2))
        let before = effect.shaderVersion
        shader.setFloatUniform("a", 1)
        XCTAssertNotEqual(before, effect.shaderVersion)
        XCTAssertNil(BlurEffect(2, 2).shaderVersion)
    }
}
