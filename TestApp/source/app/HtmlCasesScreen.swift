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
    "x<<b>y</b>z",
    "<b>x</>y",
    "<b>x</b >y",
    "a\r\nb",
    "a \t b",
    "<![CDATA[a &amp; <b>]]>c",
    "<![CDATA[open",
    "<b>x</b\n>y",
    "<b>1<p>2</p>3</b>4",
    "<strong>1<p>2</p>3</strong>4",
    "<i>1<p>2</p>3</i>4",
    "<em>1<p>2</p>3</em>4",
    "<cite>1<p>2</p>3</cite>4",
    "<dfn>1<p>2</p>3</dfn>4",
    "<u>1<p>2</p>3</u>4",
    "<s>1<p>2</p>3</s>4",
    "<strike>1<p>2</p>3</strike>4",
    "<del>1<p>2</p>3</del>4",
    "<big>1<p>2</p>3</big>4",
    "<small>1<p>2</p>3</small>4",
    "<tt>1<p>2</p>3</tt>4",
    "<sub>1<p>2</p>3</sub>4",
    "<sup>1<p>2</p>3</sup>4",
    "<font color=red>1<p>2</p>3</font>4",
    "<span style=\"color:red\">1<p>2</p>3</span>4",
    "<a href=u>1<p>2</p>3</a>4",
    "<annotation k=v>1<p>2</p>3</annotation>4",
    "<foo>1<p>2</p>3</foo>4",
    "<div><b>1</div>2</b>3",
    "<p><b>1<p>2</b>3",
    "<b>1<div>2<p>3</div>4</b>5",
    "<b>1<ul><li>2</li></ul>3</b>4",
    "<i><b>1<p>2</i>3</b>4",
    "<h2><i>1</h2>2</i>3",
    "<b>1<h3>2</h3>3</b>4",
    "<b>1<blockquote>2</b>3</blockquote>4",
    "<a href=u>1<b>2<p>3</b>4</a>5",
    "<u>1<br>2</u>3",
    "<div><annotation k=v>1</div>2</annotation>3",
    "<p>1</p></p>2",
    "<b>1</div>2</b>3",
    "a<=b>c",
    "a<é>b",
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
                if s.fontWeight == .bold { m |= 1 }
                if s.fontStyle == .italic { m |= 2 }
                if let d = s.textDecoration { if d.contains(.underline) { m |= 4 }; if d.contains(.lineThrough) { m |= 8 } }
                if s.fontSize.isSpecified { m |= 32 }
                if s.baselineShift != nil { m |= 64 }
                if s.color != nil { m |= 128 }
                for k in r.start..<r.end { mask[k] |= m }
            }
            for a in t.getStringAnnotations(start: 0, end: units.count) where a.tag == "k" { for k in a.start..<a.end { mask[k] |= 256 } }
            for l in t.linkAnnotations { for k in l.start..<l.end { mask[k] |= 16 } }
            print("HTMLCASE ours \(i) \(units.map { String($0) }.joined(separator: ",")) \(mask.map { String($0) }.joined(separator: ","))")
        }
        print("HTMLCASE ours done"); fflush(stdout)
    }
}
