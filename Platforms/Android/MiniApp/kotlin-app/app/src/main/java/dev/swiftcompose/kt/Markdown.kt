package dev.swiftcompose.kt

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.*
import androidx.compose.foundation.shape.*
import androidx.compose.foundation.text.BasicText
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.draw.*
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.*
import androidx.compose.ui.text.font.*
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.*

/** The long markdown file. MarkdownPage.swift parses and shows it the same way. */
enum class Kind { H1, H2, H3, Text, Bullet, Quote, Code, Table }
class Block(val id: Int, val kind: Kind, val text: String, val rows: List<List<String>> = emptyList())
var blocks: List<Block> = emptyList()

fun parseMarkdown(s: String): List<Block> {
    val out = ArrayList<Block>(); var code: ArrayList<String>? = null; var table = ArrayList<List<String>>()
    fun add(k: Kind, t: String, rows: List<List<String>> = emptyList()) { out.add(Block(out.size, k, t, rows)) }
    for (l in s.split("\n")) {
        if (l.startsWith("```")) { val c = code; if (c != null) { add(Kind.Code, c.joinToString("\n")); code = null } else code = ArrayList(); continue }
        val c = code; if (c != null) { c.add(l); continue }
        if (l.startsWith("|")) { if (!l.startsWith("|-")) table.add(l.split("|").filter { it.isNotEmpty() }.map { it.drop(1).dropLast(1) }); continue }
        if (table.isNotEmpty()) { add(Kind.Table, "", table); table = ArrayList() }
        if (l.isEmpty()) continue
        when {
            l.startsWith("### ") -> add(Kind.H3, l.drop(4)); l.startsWith("## ") -> add(Kind.H2, l.drop(3)); l.startsWith("# ") -> add(Kind.H1, l.drop(2))
            l.startsWith("- ") -> add(Kind.Bullet, l.drop(2)); l.startsWith("> ") -> add(Kind.Quote, l.drop(2)); else -> add(Kind.Text, l)
        }
    }
    return out
}

val boldSpan = SpanStyle(fontWeight = FontWeight.Bold); val italicSpan = SpanStyle(fontStyle = FontStyle.Italic)
val codeSpan = SpanStyle(fontSize = 14.sp, fontFamily = FontFamily.Monospace, background = Color(0xFFECE6F0))
val linkSpan = SpanStyle(color = Color(0xFF0B57D0), textDecoration = TextDecoration.Underline)

fun inline(s: String): AnnotatedString {
    val o = StringBuilder(); val spans = ArrayList<AnnotatedString.Range<SpanStyle>>(); var i = 0
    fun span(st: SpanStyle, a: Int, b: Int) { spans += AnnotatedString.Range(st, o.length, o.length + b - a); o.append(s, a, b) }
    while (i < s.length) {
        val c = s[i]; var e = -1
        if (c == '*' && s.startsWith("**", i) && s.indexOf("**", i + 2).also { e = it } >= 0) { span(boldSpan, i + 2, e); i = e + 2 }
        else if (c == '*' && s.indexOf('*', i + 1).also { e = it } >= 0) { span(italicSpan, i + 1, e); i = e + 1 }
        else if (c == '`' && s.indexOf('`', i + 1).also { e = it } >= 0) { span(codeSpan, i + 1, e); i = e + 1 }
        else if (c == '[' && s.indexOf(']', i + 1).also { e = it } >= 0 && s.indexOf(')', e) >= 0) { span(linkSpan, i + 1, e); i = s.indexOf(')', e) + 1 }
        else { o.append(c); i += 1 }
    }
    return AnnotatedString(o.toString(), spans)
}

/** The characters the page shows, without the bullets. The four speed test apps must count the same. */
fun shownCharacters(all: List<Block>): Int = all.sumOf { b ->
    when (b.kind) {
        Kind.H1, Kind.H2, Kind.H3, Kind.Code -> b.text.length
        Kind.Text, Kind.Bullet, Kind.Quote -> inline(b.text).length
        Kind.Table -> b.rows.sumOf { cells -> cells.sumOf { it.length } }
    }
}

@Composable
fun MarkdownBlock(b: Block) {
    val pad = Modifier.fillMaxWidth().padding(horizontal = 16.dp)
    val body = TextStyle(fontSize = 16.sp, color = ink)
    when (b.kind) {
        Kind.H1 -> BasicText(b.text, pad, TextStyle(fontSize = 28.sp, fontWeight = FontWeight.Bold, color = ink))
        Kind.H2 -> BasicText(b.text, pad.padding(top = 12.dp), TextStyle(fontSize = 22.sp, fontWeight = FontWeight.Bold, color = ink))
        Kind.H3 -> BasicText(b.text, pad.padding(top = 4.dp), TextStyle(fontSize = 18.sp, fontWeight = FontWeight.SemiBold, color = ink))
        Kind.Text -> BasicText(remember(b.id) { inline(b.text) }, pad, body)
        Kind.Bullet -> Row(pad, Arrangement.spacedBy(8.dp)) {
            BasicText("•", style = body)
            BasicText(remember(b.id) { inline(b.text) }, Modifier.weight(1f), body)
        }
        Kind.Quote -> Box(pad.drawBehind { drawRect(Color(0xFFCAC4D0), size = Size(4.dp.toPx(), size.height)) }.padding(start = 16.dp)) {
            BasicText(remember(b.id) { inline(b.text) }, style = TextStyle(fontSize = 16.sp, color = soft))
        }
        Kind.Code -> Box(pad.clip(RoundedCornerShape(8.dp)).background(Color(0xFFECE6F0)).horizontalScroll(rememberScrollState()).padding(12.dp)) {
            BasicText(b.text, style = TextStyle(fontSize = 13.sp, fontFamily = FontFamily.Monospace, color = ink), softWrap = false)
        }
        Kind.Table -> Column(pad.border(1.dp, Color(0xFFCAC4D0))) {
            b.rows.forEachIndexed { r, cells ->
                Row(Modifier.fillMaxWidth().background(if (r % 2 == 0) Color(0xFFF3EDF7) else Color.White)) {
                    for (c in cells) BasicText(c, Modifier.weight(1f).padding(8.dp), TextStyle(fontSize = 14.sp, fontWeight = if (r == 0) FontWeight.Bold else FontWeight.Normal, color = ink))
                }
            }
        }
    }
}

@Composable
fun Markdown(autoScroll: Boolean = false) {
    val list = rememberLazyListState()
    val density = LocalDensity.current.density
    // The speed test's scroll, one step a frame: 360 dp a second (6 a frame at 60), down to the end and back.
    if (autoScroll) LaunchedEffect(Unit) {
        var last = 0L; var down = true
        while (true) withFrameNanos { now ->
            val step = if (last == 0L) 0f else (now - last) * 360e-9f * density
            last = now
            if (if (down) !list.canScrollForward else !list.canScrollBackward) down = !down
            list.dispatchRawDelta(if (down) step else -step)
        }
    }
    Column(Modifier.fillMaxSize().background(Color.White)) {
        if (!autoScroll) Header()
        LazyColumn(Modifier.fillMaxWidth().weight(1f), state = list, verticalArrangement = Arrangement.spacedBy(10.dp)) {
            items(blocks, key = { it.id }, contentType = { it.kind }) { b -> rowBodies += 1; MarkdownBlock(b) }
        }
    }
}
