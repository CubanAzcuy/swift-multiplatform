package dev.swiftcompose.kt

import androidx.compose.ui.semantics.semantics
import androidx.compose.animation.core.*
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.*
import androidx.compose.foundation.shape.*
import androidx.compose.foundation.text.BasicText
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.draw.*
import androidx.compose.ui.geometry.*
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.*

/** The harder screen. Feed.swift is the same screen in Swift. */
val posts = List(400) { it }
val gradients = listOf(listOf(Color(0xFF6650A4), Color(0xFFEFB8C8)), listOf(Color(0xFF006874), Color(0xFF97F0FF)), listOf(Color(0xFF8B5000), Color(0xFFFFDCBE)), listOf(Color(0xFF386A20), Color(0xFFB7F397)))
val tags = listOf("Compose", "Swift", "Rendering", "Android", "Performance", "120 Hz", "Layout", "Text")
val ink = Color(0xFF1D1B20); val soft = Color(0xFF49454F)
val stories = List(20) { it }

@Composable
fun StoryStrip(id: Int) {
    LazyRow(Modifier.fillMaxWidth(), contentPadding = PaddingValues(horizontal = 16.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        items(stories, key = { it }) { i ->
            Box(Modifier.size(120.dp, 150.dp).shadow(3.dp, RoundedCornerShape(16.dp)).background(Brush.linearGradient(gradients[(id + i) % 4])).padding(12.dp), Alignment.BottomStart) {
                BasicText("Story $i", style = TextStyle(fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = Color.White), maxLines = 1)
            }
        }
    }
}

@Composable
fun Card(content: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.fillMaxWidth().padding(horizontal = 16.dp).shadow(4.dp, RoundedCornerShape(16.dp)).background(Color.White).padding(16.dp), Arrangement.spacedBy(12.dp), content = content)
}

@Composable
fun PostCard(id: Int) {
    Card {
        Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
            Box(Modifier.size(40.dp).clip(CircleShape).background(Brush.linearGradient(gradients[id % 4])))
            Column(Modifier.weight(1f).semantics(mergeDescendants = true) {}, Arrangement.spacedBy(2.dp)) {
                BasicText("Author $id", style = TextStyle(fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = ink), maxLines = 1)
                BasicText("${id % 59 + 1} minutes ago", style = TextStyle(fontSize = 13.sp, color = soft), maxLines = 1)
            }
            CounterButton(id)
        }
        BasicText("Post $id has a body that wraps over a few lines, so text layout does real work each time a new card comes in while the list is moving quickly.",
            style = TextStyle(fontSize = 15.sp, color = ink), overflow = TextOverflow.Ellipsis, maxLines = 4)
        Box(Modifier.fillMaxWidth().height(140.dp).clip(RoundedCornerShape(12.dp)).background(Brush.horizontalGradient(gradients[(id + 1) % 4])))
        FlowRow(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp), Arrangement.spacedBy(8.dp)) {
            for (t in tags) {
                Box(Modifier.border(1.dp, Color(0xFFCAC4D0), RoundedCornerShape(8.dp)).padding(horizontal = 12.dp, vertical = 6.dp)) {
                    BasicText(t, style = TextStyle(fontSize = 13.sp, color = soft), maxLines = 1)
                }
            }
        }
    }
}

@Composable
fun ChartCard(id: Int) {
    Card {
        BasicText("Chart $id", style = TextStyle(fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = ink), maxLines = 1)
        Canvas(Modifier.fillMaxWidth().height(120.dp)) {
            val w = size.width; val h = size.height; val bar = w / 24
            for (i in 0 until 24) {
                val v = ((i * 37 + id * 13) % 100) / 100f
                drawRoundRect(Color(0xFFE8DEF8), Offset(i * bar + 2.dp.toPx(), h * (1 - v)), Size(bar - 4.dp.toPx(), h * v), CornerRadius(3.dp.toPx()))
            }
            val p = Path()
            for (i in 0 until 48) {
                val y = h * (1 - ((i * 53 + id * 29) % 97) / 97f); val x = w * i / 47
                if (i == 0) p.moveTo(x, y) else p.lineTo(x, y)
            }
            drawPath(p, Color(0xFF6650A4), style = Stroke(2.dp.toPx()))
        }
    }
}

@Composable
fun LiveCard(id: Int) {
    val t = rememberInfiniteTransition()
    val pulse = t.animateFloat(0.3f, 1f, infiniteRepeatable(tween(900), RepeatMode.Reverse))
    val bar = t.animateFloat(0f, 1f, infiniteRepeatable(tween(1600, easing = LinearEasing)))
    Card {
        Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
            Box(Modifier.graphicsLayer { alpha = pulse.value }.size(12.dp).background(Color(0xFFB3261E), CircleShape))
            BasicText("Live $id", style = TextStyle(fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = ink), maxLines = 1)
        }
        Box(Modifier.fillMaxWidth().height(8.dp).background(Color(0xFFE8DEF8))) {
            Box(Modifier.graphicsLayer { scaleX = bar.value; transformOrigin = TransformOrigin(0f, 0.5f) }.fillMaxSize().background(Color(0xFF6650A4)))
        }
    }
}

@Composable
fun Feed() {
    Column(Modifier.fillMaxSize().background(Color(0xFFF7F2FA))) {
        Header()
        LazyColumn(Modifier.fillMaxWidth().weight(1f), verticalArrangement = Arrangement.spacedBy(16.dp)) {
            items(posts, key = { it }, contentType = { it % 4 }) { id ->
                rowBodies += 1
                when (id % 4) {
                    0 -> StoryStrip(id)
                    1 -> PostCard(id)
                    2 -> ChartCard(id)
                    else -> LiveCard(id)
                }
            }
        }
    }
}
