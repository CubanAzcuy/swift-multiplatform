import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// What the file by file comparison with Compose 1.13.1 found in drawing and text.
@MainActor
final class CompareDrawingTextTests: XCTestCase {
    func testOnlyUnspecifiedIsNotSpecified() {
        XCTAssertTrue(CGPoint(x: CGFloat.nan, y: 1).isSpecified)
        XCTAssertFalse(CGPoint.Unspecified.isSpecified)
        XCTAssertFalse(CGSize.Unspecified.isSpecified)
        XCTAssertTrue(CGSize.Unspecified.isEmpty())
    }

    func testRectsThatDoNotTouchIntersectToAnEmptyOne() {
        let r = CGRect(left: 0, top: 0, right: 10, bottom: 10).intersect(CGRect(left: 20, top: 0, right: 30, bottom: 10))
        XCTAssertTrue(r.isEmpty)
        XCTAssertFalse(r.contains(CGPoint(x: 15, y: 5)))
        XCTAssertEqual(r.left, 20)
        XCTAssertTrue(CGRect(left: 0, top: 0, right: 10, bottom: 10).deflate(8).isEmpty)
    }

    func testRoundRectScalesRadiiLargerThanTheSides() {
        let pill = RoundRect(left: 0, top: 0, right: 100, bottom: 40, radiusX: 50, radiusY: 50)
        // Radius 20 after scaling: inside the circle around (20, 20), outside the unscaled one.
        XCTAssertTrue(pill.contains(CGPoint(x: 7, y: 7)))
        XCTAssertFalse(pill.contains(CGPoint(x: 1, y: 1)))
    }

    func testPixelsRoundHalvesUp() {
        XCTAssertEqual(CGPoint(x: -2.5, y: 2.5).round(), IntOffset(-2, 3))
        XCTAssertEqual(IntRect(left: -3, top: 0, right: 0, bottom: 0).center.x, -2)
        XCTAssertEqual(Density(density: 2).roundToPx(CGFloat.infinity), Int(Int32.max))
    }

    func testTextUnitArithmetic() {
        XCTAssertEqual(16.sp * 1.5, 24.sp)
        XCTAssertEqual(-(1.em) / 2, TextUnit.em(-0.5))
        XCTAssertEqual(lerp(10.sp, 20.sp, 0.5), 15.sp)
        XCTAssertEqual(lerp(0, 10, 0.25), 3)
    }

    func testNonLinearFontScaling() {
        XCTAssertNil(FontScaleConverterFactory.forScale(1))
        XCTAssertEqual(FontScaleConverterFactory.forScale(2)!.convertSpToDp(24), 36)
        XCTAssertEqual(FontScaleConverterFactory.forScale(2)!.convertDpToSp(36), 24)
        XCTAssertEqual(FontScaleConverterFactory.forScale(3)!.convertSpToDp(10), 30)
        // Between the tables of 1.5 and 1.8.
        XCTAssertEqual(FontScaleConverterFactory.forScale(1.65)!.convertSpToDp(8), 13.2, accuracy: 0.001)
    }

    func testPaintersCompareWhatTheyDraw() {
        XCTAssertEqual(ColorPainter(.red), ColorPainter(.red))
        XCTAssertNotEqual(ColorPainter(.red), ColorPainter(.white))
        let brush = Brush.linearGradient([.red, .white], start: .zero, end: CGPoint(x: 30, y: 10))
        XCTAssertEqual(BrushPainter(brush), BrushPainter(brush))
        XCTAssertEqual(BrushPainter(brush).intrinsicSize, CGSize(width: 30, height: 10))
        XCTAssertTrue(BrushPainter(.solid(.red)).intrinsicSize.isUnspecified)
    }

    func testTintBlendsAPlainColorAsItsModeSays() {
        let half = Color(1, 0, 0, 0.5), green = Color(0, 1, 0, 1)
        let over = ColorFilter.tint(half, blendMode: .SrcOver).apply(green)
        XCTAssertEqual(over.r, 0.5, accuracy: 0.01)
        XCTAssertEqual(over.g, 0.5, accuracy: 0.01)
        XCTAssertEqual(over.a, 1, accuracy: 0.01)
        XCTAssertEqual(ColorFilter.tint(half, blendMode: .DstOut).apply(green).a, 0.5, accuracy: 0.01)
    }

    func testPathBuilderRelativeCommandsAndParser() {
        let nodes = PathBuilder().moveTo(0, 0).quadToRelative(1, 1, 2, 0).reflectiveQuadToRelative(2, 0).close().nodes
        XCTAssertEqual(nodes, [.moveTo(0, 0), .relativeQuadTo(1, 1, 2, 0), .relativeReflectiveQuadTo(2, 0), .close])
        XCTAssertEqual(PathParser().parsePathString("M0 0 L10 0").toNodes(), [.moveTo(0, 0), .lineTo(10, 0)])
    }

    func testAFaceIsChosenByTheCssRules() {
        func pick(_ want: Int, _ faces: [Int]) -> Int {
            FontMatcher().matchFont(faces.map { Font("x", weight: FontWeight($0)) }, FontWeight(want), .normal)[0].weight.weight
        }
        XCTAssertEqual(pick(600, [400, 900]), 900)
        XCTAssertEqual(pick(300, [100, 400]), 100)
        XCTAssertEqual(pick(400, [300, 500]), 500)
        XCTAssertEqual(pick(500, [400, 600]), 400)
    }

    func testAFontFileIsSetToTheWeightItIsDeclaredWith() {
        let url = URL(fileURLWithPath: "/tmp/a.ttf")
        XCTAssertEqual(Font(file: url, weight: .bold).variationSettings, ["wght": 700, "ital": 0])
        XCTAssertEqual(Font(file: url, weight: .bold, variationSettings: [String: CGFloat]()).variationSettings, [:])
    }

    func testTextValues() {
        XCTAssertEqual(SpanStyle(baselineShift: .Unspecified), SpanStyle(baselineShift: .Unspecified))
        XCTAssertEqual("abcd".substring(TextRange(3, 1)), "bc")
        XCTAssertTrue(TextRange(0, 5).contains(TextRange(1, 3)))
        XCTAssertEqual(lerp(TextIndent(firstLine: 10.sp), TextIndent(firstLine: 20.sp), 0.5).firstLine, 15.sp)
        XCTAssertEqual(lerp(FontWeight.W100, FontWeight.W900, 0.5).weight, 500)
    }

    func testStringAnnotationRangesMeetAsComposeHasIt() {
        let text = AnnotatedString("hello", stringAnnotations: [.init("a", start: 2, end: 2, tag: "t"), .init("b", start: 2, end: 4, tag: "t")])
        XCTAssertEqual(text.getStringAnnotations(tag: "t", start: 2, end: 5).map(\.item), ["a", "b"])
        XCTAssertTrue(text.hasStringAnnotations(tag: "t", start: 2, end: 2))
        XCTAssertFalse(text.hasStringAnnotations(tag: "t", start: 4, end: 5))
    }

    func testMatrixMapsAndInvertsAsComposeDoes() {
        var m = Matrix()
        m.translate(x: 10, y: 20)
        m.scale(x: 2, y: 3)
        XCTAssertEqual(m.map(CGPoint(x: 1, y: 1)), CGPoint(x: 12, y: 23))
        var back = m
        back.invert()
        XCTAssertEqual(back.map(CGPoint(x: 12, y: 23)), CGPoint(x: 1, y: 1))
        var turned = Matrix()
        turned.rotateZ(90)
        XCTAssertEqual(turned.map(CGPoint(x: 1, y: 0)).y, 1, accuracy: 1e-5)
    }

    func testColorLongAndHsv() {
        XCTAssertEqual(Color.fromColorLong(Color(0xFF336699).toColorLong()), Color(0xFF336699))
        XCTAssertEqual(Color.hsv(120, 1, 1), Color(0, 1, 0))
        XCTAssertEqual(Color.hsl(240, 1, 0.5), Color(0, 0, 1))
    }

    func testTextFieldValueAndLocaleList() {
        XCTAssertEqual(TextFieldValue(text: "ab").selection, TextRange(0))
        XCTAssertEqual(TextFieldValue(text: "ab", selection: TextRange(1, 9)).selection, TextRange(1, 2))
        XCTAssertEqual(LocaleList("en, ja-JP").tags, ["en", "ja-JP"])
    }

    func testPathSegmentsSvgAndReverse() {
        let path = Path()
        path.addSvg("M0 0 L10 0 L10 10 Z")
        XCTAssertEqual(path.iterator().map(\.type), [.move, .line, .line, .close])
        XCTAssertEqual(path.toSvg(), "M0.0 0.0L10.0 0.0 10.0 10.0Z")
        XCTAssertEqual(path.computeDirection(), .clockwise)
        XCTAssertEqual(path.reverse().computeDirection(), .counterClockwise)
        XCTAssertEqual(path.divide().count, 1)
    }

    func testColorSpacesConvertAsCompose() {
        let linear = ColorSpaces.Srgb.connect(ColorSpaces.LinearSrgb).transform(0.5, 0.5, 0.5)
        XCTAssertEqual(linear[0], 0.21404, accuracy: 1e-4)
        let lab = ColorSpaces.Srgb.connect(ColorSpaces.CieLab).transform(1, 1, 1)
        XCTAssertEqual(lab[0], 100, accuracy: 0.01)
        let red = Color(red: 1, green: 0, blue: 0, colorSpace: ColorSpaces.DisplayP3)
        XCTAssertEqual(red.r, 1.093, accuracy: 0.002)
        XCTAssertTrue(ColorSpaces.DisplayP3.isWideGamut)
        XCTAssertFalse(ColorSpaces.Srgb.isWideGamut)
    }

    func testPathHitTesterFollowsCurves() {
        let oval = Path()
        oval.addOval(CGRect(x: 0, y: 0, width: 100, height: 100))
        let tester = PathHitTester(oval)
        XCTAssertTrue(tester.contains(CGPoint(x: 50, y: 50)))
        XCTAssertFalse(tester.contains(CGPoint(x: 5, y: 5)))
        XCTAssertTrue(tester.contains(CGPoint(x: 50, y: 2)))
        XCTAssertEqual(findFirstCubicRoot(-0.5, -1.0 / 6, 1.0 / 6, 0.5), 0.5, accuracy: 1e-5)
    }

    func testStringCaseAndInclusion() {
        XCTAssertEqual("istanbul".capitalize(Locale(identifier: "tr")), "\u{130}stanbul")
        XCTAssertEqual("ABC".decapitalize(Locale(identifier: "en")), "aBC")
        XCTAssertTrue(TextInclusionStrategy.ContainsCenter.isIncluded(CGRect(x: 0, y: 0, width: 10, height: 10), CGRect(x: 4, y: 4, width: 2, height: 2)))
        XCTAssertFalse(TextInclusionStrategy.ContainsAll.isIncluded(CGRect(x: 0, y: 0, width: 10, height: 10), CGRect(x: 4, y: 4, width: 2, height: 2)))
    }

    func testPathMeasurePassesOverAStrayMove() {
        let path = Path()
        path.moveTo(50, 50)
        path.moveTo(0, 0)
        path.lineTo(10, 0)
        let measure = PathMeasure()
        measure.setPath(path, forceClosed: false)
        XCTAssertEqual(measure.length, 10, accuracy: 1e-4)
    }
}
