import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformRuntime

/// Prints how `fromHtml` reads each case; ShaderActivity prints Android's own answer beside it. Made by htmlgen.py.
private let htmlCases: [String] = [
    "plain",
    "<b>bold</b> rest",
    "<b>open",
    "a</b>b",
    "<b>x<i>y</b>z</i>w",
    "<p>one<p>two",
    "<p>one</p>two<p>three</p>",
    "a<br>b<br/>c</br>d",
    "<b>x</p>y</b>z",
    "<div>a<div>b</div>c</div>d",
    "1 < 2 and 3 > 2",
    "a <3 b",
    "a < b>c",
    "&amp; &lt; &bogus; &copy &nbsp;x",
    "&#65;&#x42;&#;&#xZ;",
    "&ampx &lt",
    "AT&T <b>R&D</b>",
    "<a href=\"u\">link</a>",
    "<a href=u>link</a> x",
    "<a href='u'>q</a>",
    "<a>no href</a>z",
    "<a href=\"u>text</a> more\" > after",
    "<b title=\"a>b\">t</b>",
    "<b title=\"open>text</b> rest",
    "<b title=it's>t</b>u",
    "<![CDATA[raw <b>x</b>]]>after",
    "a<![CDATA[b]]>c",
    "<!-- c -->x",
    "<!-- never closed <b>x</b>",
    "a<!-->b-->c",
    "<!DOCTYPE html><b>x</b>",
    "<?php echo 1 ?>x",
    "<B>UP</B>lo",
    "<b/>x",
    "<b />x</b>y",
    "<foo>u</foo>v",
    "<foo/>u",
    "</foo>u",
    "<h1>T</h1>b",
    "<h1>T<p>x</h1>y",
    "<strong>a<em>b</strong>c</em>d",
    "<u>a<u>b</u>c</u>d",
    "<s>a</s><strike>b</strike><del>c</del>d",
    "<sup>a</sup><sub>b</sub><big>c</big><small>d</small>e",
    "<font color=\"#ff0000\">r</font>x",
    "<font color=red>r</font>x",
    "<span style=\"color:#ff0000\">r</span>x",
    "<b",
    "<b x",
    "x<",
    "x</",
    "x</ b>y",
    "<b>x</b y>z",
    "< b>x",
    "<b><b>x</b>y</b>z",
    "  a   b\n c ",
    "a <b> b</b> c",
    "<p> a </p> b",
    "<b>a<table><tr><td>b</td></tr></table>c</b>d",
    "<title>t</title>x",
    "<script>a<b></script>x",
    "<style>p{}</style>x",
    "<textarea>a<b>c</b></textarea>x",
    "<select><option>a<option>b</select>x",
    "a\tb",
    "<blockquote>q</blockquote>x",
    "<html><head></head><body>b</body></html>",
    "<b>1<p>2</b>3</p>4",
    "<a href=\"1\">x<a href=\"2\">y</a>z",
    "&lt;b&gt;x",
    "&#128512;x",
    "<b =x>y</b>",
    "<b a=1 a=2>y</b>z",
    "<tt>m</tt>x",
    "<cite>c</cite><dfn>d</dfn>x",
]

@Composable
public func HtmlCasesScreen() {
    LaunchedEffect(true) { _ in
        for (i, html) in htmlCases.enumerated() {
            let t = AnnotatedString.fromHtml(html), units = Array(t.text.utf16)
            var mask = [Int](repeating: 0, count: units.count)
            for r in t.spanStyles {
                let s = r.item
                var m = 0
                if s.fontWeight == .Bold { m |= 1 }
                if s.fontStyle == .italic { m |= 2 }
                if let d = s.textDecoration { if d.contains(.underline) { m |= 4 }; if d.contains(.lineThrough) { m |= 8 } }
                if s.fontSize.isSpecified { m |= 32 }
                if s.baselineShift != nil { m |= 64 }
                if s.color != nil { m |= 128 }
                for k in r.start..<r.end { mask[k] |= m }
            }
            for l in t.linkAnnotations { for k in l.start..<l.end { mask[k] |= 16 } }
            print("HTMLCASE ours \(i) \(units.map { String($0) }.joined(separator: ",")) \(mask.map { String($0) }.joined(separator: ","))")
        }
        print("HTMLCASE ours done"); fflush(stdout)
    }
}
