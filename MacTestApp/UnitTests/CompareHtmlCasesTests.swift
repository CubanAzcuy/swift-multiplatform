import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
import SwiftMultiplatformRuntime
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif

/// Whole and broken markup, and how a phone with Android 14 reads it (Html.fromHtml in compact mode, as Compose calls it), recorded
/// with TestApp's `html` screen. Per character: 1 bold, 2 italic, 4 underline, 8 strikethrough, 16 link, 32 size, 64 baseline,
/// 128 colour, 256 annotation, 512 background.
@MainActor
final class CompareHtmlCasesTests: XCTestCase {
    private static let cases: [(html: String, text: String, marks: String)] = [
        ("plain", "plain", "0,0,0,0,0"),
        ("<b>bold</b> rest", "bold rest", "1,1,1,1,0,0,0,0,0"),
        ("<b>open", "open", "1,1,1,1"),
        ("a</b>b", "ab", "0,0"),
        ("<b>x<i>y</b>z</i>w", "xyzw", "1,3,2,0"),
        ("<p>one<p>two", "one\ntwo\n", "0,0,0,0,0,0,0,0"),
        ("<p>one</p>two<p>three</p>", "one\ntwo\nthree\n", "0,0,0,0,0,0,0,0,0,0,0,0,0,0"),
        ("a<br>b<br/>c</br>d", "a\nb\ncd", "0,0,0,0,0,0"),
        ("<b>x</p>y</b>z", "xyz", "1,1,0"),
        ("<div>a<div>b</div>c</div>d", "a\nb\nc\nd", "0,0,0,0,0,0,0"),
        ("1 < 2 and 3 > 2", "1 < 2 and 3 > 2", "0,0,0,0,0,0,0,0,0,0,0,0,0,0,0"),
        ("a <3 b", "a ", "0,0"),
        ("a < b>c", "a < b>c", "0,0,0,0,0,0,0"),
        ("&amp; &lt; &bogus; &copy &nbsp;x", "& < &bogus; © \u{A0}x", "0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0"),
        ("&#65;&#x42;&#;&#xZ;", "AB&#;&#xZ;", "0,0,0,0,0,0,0,0,0,0"),
        ("&ampx &lt", "&ampx <", "0,0,0,0,0,0,0"),
        ("AT&T <b>R&D</b>", "AT&T R&D", "0,0,0,0,0,1,1,1"),
        ("<a href=\"u\">link</a>", "link", "16,16,16,16"),
        ("<a href=u>link</a> x", "link x", "16,16,16,16,0,0"),
        ("<a href='u'>q</a>", "q", "16"),
        ("<a>no href</a>z", "no hrefz", "0,0,0,0,0,0,0,0"),
        ("<a href=\"u>text</a> more\" > after", "after", "16,16,16,16,16"),
        ("<b title=\"a>b\">t</b>", "t", "1"),
        ("<b title=\"open>text</b> rest", "", ""),
        ("<b title=it's>t</b>u", "tu", "1,0"),
        ("<![CDATA[raw <b>x</b>]]>after", "raw <b>x</b>after", "0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0"),
        ("a<![CDATA[b]]>c", "abc", "0,0,0"),
        ("<!-- c -->x", "x", "0"),
        ("<!-- never closed <b>x</b>", "", ""),
        ("a<!-->b-->c", "ac", "0,0"),
        ("<!DOCTYPE html><b>x</b>", "x", "1"),
        ("<?php echo 1 ?>x", "x", "0"),
        ("<B>UP</B>lo", "UPlo", "1,1,0,0"),
        ("<b/>x", "x", "0"),
        ("<b />x</b>y", "xy", "0,0"),
        ("<foo>u</foo>v", "uv", "0,0"),
        ("<foo/>u", "u", "0"),
        ("</foo>u", "u", "0"),
        ("<h1>T</h1>b", "T\nb", "33,0,0"),
        ("<h1>T<p>x</h1>y", "T\nxy\n", "33,0,0,0,0"),
        ("<strong>a<em>b</strong>c</em>d", "abcd", "1,3,2,0"),
        ("<u>a<u>b</u>c</u>d", "abcd", "4,4,4,0"),
        ("<s>a</s><strike>b</strike><del>c</del>d", "abcd", "8,8,8,0"),
        ("<sup>a</sup><sub>b</sub><big>c</big><small>d</small>e", "abcde", "64,64,32,32,0"),
        ("<font color=\"#ff0000\">r</font>x", "rx", "128,0"),
        ("<font color=red>r</font>x", "rx", "128,0"),
        ("<span style=\"color:#ff0000\">r</span>x", "rx", "128,0"),
        ("<b", "", ""),
        ("<b x", "", ""),
        ("x<", "x<", "0,0"),
        ("x</", "x", "0"),
        ("x</ b>y", "xy", "0,0"),
        ("<b>x</b y>z", "xz", "1,1"),
        ("< b>x", "< b>x", "0,0,0,0,0"),
        ("<b><b>x</b>y</b>z", "xyz", "1,1,0"),
        ("  a   b\n c ", "a b c ", "0,0,0,0,0,0"),
        ("a <b> b</b> c", "a b c", "0,0,1,0,0"),
        ("<p> a </p> b", "a \nb", "0,0,0,0"),
        ("<b>a<table><tr><td>b</td></tr></table>c</b>d", "abcd", "1,1,1,0"),
        ("<title>t</title>x", "tx", "0,0"),
        ("<script>a<b></script>x", "a<b>x", "0,0,0,0,0"),
        ("<style>p{}</style>x", "p{}x", "0,0,0,0"),
        ("<textarea>a<b>c</b></textarea>x", "acx", "0,1,0"),
        ("<select><option>a<option>b</select>x", "abx", "0,0,0"),
        ("a\tb", "a\tb", "0,0,0"),
        ("<blockquote>q</blockquote>x", "q\nx", "0,0,0"),
        ("<html><head></head><body>b</body></html>", "b", "0"),
        ("<b>1<p>2</b>3</p>4", "1\n23\n4", "1,0,1,0,0,0"),
        ("<a href=\"1\">x<a href=\"2\">y</a>z", "xyz", "16,16,0"),
        ("&lt;b&gt;x", "<b>x", "0,0,0,0"),
        ("&#128512;x", "😀x", "0,0,0"),
        ("<b =x>y</b>", "y", "1"),
        ("<b a=1 a=2>y</b>z", "yz", "1,0"),
        ("<tt>m</tt>x", "mx", "0,0"),
        ("<cite>c</cite><dfn>d</dfn>x", "cdx", "2,2,0"),
        ("x<<b>y</b>z", "xyz", "0,1,0"),
        ("<b>x</>y", "xy", "1,0"),
        ("<b>x</b >y", "xy", "1,0"),
        ("a\r\nb", "a b", "0,0,0"),
        ("a \t b", "a \t b", "0,0,0,0,0"),
        ("<![CDATA[a &amp; <b>]]>c", "a &amp; <b>c", "0,0,0,0,0,0,0,0,0,0,0,0"),
        ("<![CDATA[open", "", ""),
        ("<b>x</b\n>y", "xy", "1,0"),
        ("<b>1<p>2</p>3</b>4", "1\n2\n34", "1,0,1,0,1,0"),
        ("<strong>1<p>2</p>3</strong>4", "1\n2\n34", "1,0,1,0,1,0"),
        ("<i>1<p>2</p>3</i>4", "1\n2\n34", "2,0,2,0,2,0"),
        ("<em>1<p>2</p>3</em>4", "1\n2\n34", "2,0,2,0,2,0"),
        ("<cite>1<p>2</p>3</cite>4", "1\n2\n34", "2,0,2,0,2,0"),
        ("<dfn>1<p>2</p>3</dfn>4", "1\n2\n34", "2,0,2,0,2,0"),
        ("<u>1<p>2</p>3</u>4", "1\n2\n34", "4,0,4,0,4,0"),
        ("<s>1<p>2</p>3</s>4", "1\n2\n34", "8,0,8,0,8,0"),
        ("<strike>1<p>2</p>3</strike>4", "1\n2\n34", "8,0,8,0,8,0"),
        ("<del>1<p>2</p>3</del>4", "1\n2\n34", "8,8,8,0,0,0"),
        ("<big>1<p>2</p>3</big>4", "1\n2\n34", "32,0,32,0,32,0"),
        ("<small>1<p>2</p>3</small>4", "1\n2\n34", "32,0,32,0,32,0"),
        ("<tt>1<p>2</p>3</tt>4", "1\n2\n34", "0,0,0,0,0,0"),
        ("<sub>1<p>2</p>3</sub>4", "1\n2\n34", "64,0,64,0,64,0"),
        ("<sup>1<p>2</p>3</sup>4", "1\n2\n34", "64,0,64,0,64,0"),
        ("<font color=red>1<p>2</p>3</font>4", "1\n2\n34", "128,0,0,0,0,0"),
        ("<span style=\"color:red\">1<p>2</p>3</span>4", "1\n2\n34", "128,0,0,0,0,0"),
        ("<a href=u>1<p>2</p>3</a>4", "1\n2\n34", "16,0,0,0,0,0"),
        ("<annotation k=v>1<p>2</p>3</annotation>4", "1\n2\n34", "256,256,256,256,256,0"),
        ("<foo>1<p>2</p>3</foo>4", "1\n2\n34", "0,0,0,0,0,0"),
        ("<div><b>1</div>2</b>3", "1\n23", "1,0,1,0"),
        ("<p><b>1<p>2</b>3", "1\n23\n", "1,0,1,0,0"),
        ("<b>1<div>2<p>3</div>4</b>5", "1\n2\n3\n45", "1,0,1,0,1,0,1,0"),
        ("<i><b>1<p>2</i>3</b>4", "1\n234\n", "3,0,3,1,0,0"),
        ("<h2><i>1</h2>2</i>3", "1\n23", "35,0,2,0"),
        ("<b>1<h3>2</h3>3</b>4", "1\n2\n34", "1,0,33,0,1,0"),
        ("<b>1<blockquote>2</b>3</blockquote>4", "1\n23\n4", "1,0,1,0,0,0"),
        ("<a href=u>1<b>2<p>3</b>4</a>5", "12\n345\n", "16,17,0,1,0,0,0"),
        ("<u>1<br>2</u>3", "1\n23", "4,4,4,0"),
        ("<div><annotation k=v>1</div>2</annotation>3", "1\n23", "256,0,0,0"),
        ("<p>1</p></p>2", "1\n2", "0,0,0"),
        ("<b>1</div>2</b>3", "123", "1,1,0"),
        ("a<=b>c", "ac", "0,1"),
        ("a<é>b", "ab", "0,0"),
        ("<del>1<p>2<p>3</del>4", "1\n2\n3\n4", "8,8,8,0,0,0,0"),
        ("<del>1<b>2<p>3</p>4</b>5</del>6", "12\n3\n456", "8,9,8,9,0,1,0,0"),
        ("<del>1<div>2</div>3</del>4", "1\n2\n34", "8,8,8,8,8,0"),
        ("<del><p>1</p><p>2</p></del>3", "1\n2\n3", "8,0,0,0,0"),
        ("<del>1</del>2<p>3</p>", "12\n3\n", "8,0,0,0,0"),
        ("<div><del>1</div>2</del>3", "1\n23", "8,0,8,0"),
        ("<p><del>1</p>2</del>3", "1\n23", "8,0,8,0"),
        ("<p>1<del>2<p>3</del>4", "12\n3\n4\n", "0,8,8,8,0,0,0"),
        ("<b><del>1<p>2</p>3</del>4</b>5", "1\n2\n345", "9,9,9,1,1,1,0"),
        ("<del>1<h2>2</h2>3</del>4", "1\n2\n34", "8,8,41,8,8,0"),
        ("<ins>1<p>2</p>3</ins>4", "1\n2\n34", "0,0,0,0,0,0"),
        ("x<<<b>y</b>z", "xyz", "0,1,0"),
        ("x<<y", "x", "0"),
        ("<font color=red>1<div>2</font>3</div>4", "1\n23\n4", "128,0,0,0,0,0"),
        ("<p><font color=red>1</p>2</font>3", "1\n23", "128,0,0,0"),
        ("<b><font color=red>1<p>2</b>3</font>4", "1\n234\n", "129,0,1,0,0,0"),
        ("<font color=red><b>1<p>2</font>3</b>4", "1\n234\n", "129,0,1,1,0,0"),
        ("a<=>b", "ab", "0,0"),
        ("a<.b>c</b>d", "acd", "0,0,0"),
        ("a<b=c>d</b>e", "ade", "0,0,0"),
        ("<annotation k=v>1<b>2<p>3</annotation>4</b>5", "12\n3\n45", "256,257,256,257,256,1,0"),
        ("<annotation k=v><div>1</div>2</annotation>3", "1\n23", "256,256,256,0"),
        ("<p><annotation k=v>1</p>2</annotation>3", "1\n23", "256,0,0,0"),
        ("<del>1<b>2</del>3</b>4", "1234", "8,9,1,0"),
        ("<p>1<annotation k=v>2<p>3</annotation>4", "12\n3\n4\n", "0,256,256,256,256,0,0"),
        ("<del>1<i>2<del>3</del>4</i>5</del>6", "123456", "8,10,10,10,8,0"),
        ("<del><del>1<p>2</p>3</del>4</del>5", "1\n2\n345", "8,8,8,8,8,0,0"),
        ("<p>1<del>2</p>3<p>4</del>5", "12\n3\n4\n5", "0,8,0,8,8,8,0,0"),
        ("<annotation k=v>1<del>2<p>3</p>4</del>5</annotation>6", "12\n3\n456", "256,264,264,264,256,256,256,0"),
        ("<del>1<blockquote>2<p>3</p>4</blockquote>5</del>6", "1\n2\n3\n4\n56", "8,8,8,8,8,0,0,0,0,0"),
        ("<p style=\"color:red\">1</p>2", "1\n2", "128,0,0"),
        ("<p style=\"text-decoration:line-through\">1</p>2", "1\n2", "8,0,0"),
        ("<p style=\"background:red\">1</p>2", "1\n2", "512,0,0"),
        ("<p style=\"background-color:#00ff00;color:blue\">1<b>2</b></p>3", "12\n3", "0,1,0,0"),
        ("<div style=\"color:red\">1</div>2", "1\n2", "0,0,0"),
        ("<h1 style=\"color:red\">1</h1>2", "1\n2", "33,0,0"),
        ("<blockquote style=\"color:red\">1</blockquote>2", "1\n2", "0,0,0"),
        ("<del>1<p style=\"text-decoration:line-through\">2</p>3</del>4", "1\n2\n34", "8,8,8,8,8,0"),
        ("<del>1<p>2</p><p>3</p>4</del>5<del>6</del>", "1\n2\n3\n456", "8,8,8,0,0,0,0,0,8"),
        ("<span style=\"background:red\">1</span>2", "12", "512,0"),
        ("<span style=\"text-decoration:line-through\">1</span>2", "12", "8,0"),
        ("<span style=\"text-decoration:underline\">1</span>2", "12", "0,0"),
        ("<span style=\"color : red ; x\">1</span>2", "12", "128,0"),
        ("<span style=\"COLOR:RED\">1</span>2", "12", "0,0"),
        ("<p style=\"text-align:center\">1</p>2", "1\n2", "0,0,0"),
        ("<b style=\"color:red\">1</b>2", "12", "1,0"),
        ("<div><del>1<p>2</p>3</div>4</del>5", "1\n2\n3\n45", "8,8,8,0,0,0,8,0"),
        ("<font color=\"nope\">1</font>2", "12", "0,0"),
        ("<font color=\"#12\">1</font>2", "12", "128,0"),
        ("<span style=\"color:rgb(1,2,3)\">1</span>2", "12", "0,0"),
        ("<span style=\"color:red;background:blue\">1</span>2", "12", "0,0"),
        ("<span style=\"color:red; background:blue\">1</span>2", "12", "640,0"),
        ("<span style=\"color:red;\">1</span>2", "12", "128,0"),
        ("<span style=\" color :  red;; x:y\">1</span>2", "12", "128,0"),
        ("<span style=\"x-color:red\">1</span>2", "12", "0,0"),
        ("<span style=\"foreground:red\">1</span>2", "12", "0,0"),
        ("<span style=\"color:red;text-decoration:line-through;\">1</span>2", "12", "0,0"),
        ("<span style=\"text-decoration:LINE-THROUGH;\">1</span>2", "12", "8,0"),
        ("<span style=\"background-color : #0000ff;\">1</span>2", "12", "512,0"),
        ("<span style=\"color:RED\">1</span>2", "12", "128,0"),
        ("<span style=\"color:\">1</span>2", "12", "0,0"),
        ("<span style=\"color\">1</span>2", "12", "0,0"),
        ("<span style=\"color:#f00\">1</span>2", "12", "128,0"),
        ("<span style=\"color:#80ff0000\">1</span>2", "12", "0,0"),
        ("<span style=\"color:16711680\">1</span>2", "12", "128,0"),
        ("<span style=\"color:nope; color:red\">1</span>2", "12", "0,0"),
        ("<span style=\"color:red!\">1</span>2", "12", "128,0"),
        ("<del><del><del>1<p>2</p>3</del>4</del>5</del>6", "1\n2\n3456", "8,8,8,8,8,8,0,0"),
    ]

    func testReadsMarkupAsAndroidDoes() {
        for c in Self.cases {
            let t = AnnotatedString.fromHtml(c.html)
            XCTAssertEqual(t.text, c.text, c.html)
            guard t.text == c.text else { continue }
            XCTAssertEqual(marks(t), c.marks, c.html)
        }
    }

    // The table says only that a style of a kind is there: here are its values (Html.android.kt, AnnotatedString.fromHtml).
    func testStyleValuesLinksAlignmentAndLists() {
        func span(_ html: String) -> SpanStyle { AnnotatedString.fromHtml(html).spanStyles.first?.item ?? SpanStyle() }
        XCTAssertEqual(span("<big>a</big>").fontSize, .em(1.25))
        XCTAssertEqual(span("<small>a</small>").fontSize, .em(0.8))
        XCTAssertEqual(span("<h1>a</h1>").fontSize, .em(1.5))
        XCTAssertEqual(span("<sub>a</sub>").baselineShift, .Subscript)
        XCTAssertEqual(span("<sup>a</sup>").baselineShift, .Superscript)
        XCTAssertEqual(span("<font color=\"#ff0000\">a</font>").color, Color(1, 0, 0))
        XCTAssertEqual(span("<font color=\"blue\">a</font>").color, Color(0, 0, 1))
        guard case .url(let url, _)? = AnnotatedString.fromHtml("<a href=\"https://a.example/x\">a</a>").linkAnnotations.first?.item
        else { return XCTFail("no link") }
        XCTAssertEqual(url, "https://a.example/x")
        XCTAssertEqual(AnnotatedString.fromHtml("<p style=\"text-align:center\">1</p>2").paragraphStyles.first?.item.textAlign, .center)
        // Each item is a paragraph of its own, as with withBulletListItem: no line break stands between them.
        XCTAssertEqual(AnnotatedString.fromHtml("<ul><li>one</li><li>two</li></ul>").text, "onetwo")
        XCTAssertEqual(AnnotatedString.fromHtml("<ul><li>one</li><li>two</li></ul>").bulletAnnotations.map(\.start), [0, 3])
    }

    private func marks(_ t: AnnotatedString) -> String {
        var mask = [Int](repeating: 0, count: t.text.utf16.count)
        for r in t.spanStyles {
            let s = r.item
            var m = 0
            if s.fontWeight == .bold { m |= 1 }
            if s.fontStyle == .italic { m |= 2 }
            if let d = s.textDecoration { if d.contains(.underline) { m |= 4 }; if d.contains(.lineThrough) { m |= 8 } }
            if s.fontSize.isSpecified { m |= 32 }
            if s.baselineShift != nil { m |= 64 }
            if s.color != nil { m |= 128 }
            if s.background != nil { m |= 512 }
            for k in r.start..<r.end { mask[k] |= m }
        }
        for a in t.getStringAnnotations(start: 0, end: mask.count) where a.tag == "k" { for k in a.start..<a.end { mask[k] |= 256 } }
        for l in t.linkAnnotations { for k in l.start..<l.end { mask[k] |= 16 } }
        return mask.map { String($0) }.joined(separator: ",")
    }
}
