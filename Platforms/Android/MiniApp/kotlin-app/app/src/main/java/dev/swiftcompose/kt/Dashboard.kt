package dev.swiftcompose.kt

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlin.math.sin

/** The Lab app's complex dashboard, as Dashboard.swift: about 70 elements a card and a chart that moves every frame. */
private val dashPalette = listOf(Color(0xFF0A84FF), Color(0xFF34C759), Color(0xFFF28C33), Color(0xFFBF66F2), Color(0xFFF25973))
private val dashDark = Color(0xFF1D1B20)
private val dashGrey = Color(0xFF5F5F64)
private val dashPanel = Color(0xFFE6E6EB)
private val dashRegions = listOf("us-east", "eu-west", "ap-south")

/** `full`: every visible card runs again each frame; otherwise only its chart. `live`: the chart moves. */
@Composable
fun DashboardScreen(cards: Int, live: Boolean, full: Boolean) {
    val tick = remember { mutableIntStateOf(0) }
    LaunchedEffect(live) { while (live) withFrameNanos { tick.intValue += 1 } }
    LazyColumn(Modifier.fillMaxSize().background(Color.White), contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        items(cards, key = { it }, contentType = { "card" }) { i ->
            if (full) DashCard(i, tick.intValue, null) else DashCard(i, 0, tick)
        }
    }
}

@Composable
private fun DashText(text: String, size: Int, color: Color, weight: FontWeight = FontWeight.Normal, maxLines: Int = Int.MAX_VALUE, modifier: Modifier = Modifier) {
    BasicText(text, modifier, TextStyle(color, size.sp, weight), maxLines = maxLines)
}

@Composable
private fun DashCard(index: Int, tickValue: Int, tick: IntState?) {
    rowBodies++
    val accent = dashPalette[index % dashPalette.size]
    var starred by rememberSaveable { mutableStateOf(false) }
    Column(Modifier.fillMaxWidth().background(Color(0xFFF2F2F7), RoundedCornerShape(16.dp)).padding(16.dp), Arrangement.spacedBy(12.dp)) {
        Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(12.dp)) {
            Box(Modifier.size(44.dp).background(accent, RoundedCornerShape(12.dp)), Alignment.Center) { DashText("${index % 100}", 16, dashDark, FontWeight.SemiBold) }
            Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
                DashText("Service $index · region ${dashRegions[index % 3]}", 17, dashDark, FontWeight.SemiBold, 1)
                DashText("Latency, throughput and error budget for the last hour. Tap the star to pin this card to the top of your dashboard.", 13, dashGrey)
            }
            Box(Modifier.size(36.dp).background(if (starred) Color(0xFFFFEDB3) else dashPanel, RoundedCornerShape(18.dp)).clickable { starred = !starred }, Alignment.Center) {
                DashText(if (starred) "★" else "☆", 18, dashDark)
            }
        }
        Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp)) {
            DashTile("p50", "${12 + index % 9} ms", accent)
            DashTile("p99", "${80 + index % 40} ms", accent)
            DashTile("rps", "${1000 + index * 13 % 900}", accent)
            DashTile("errors", "0.${index % 10}%", accent)
        }
        if (tick != null) DashScopedChart(index, tick, accent) else DashChart(index, tickValue, accent)
        Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(6.dp)) {
            for (tag in listOf("prod", "k8s", "v${index % 7}.${index % 4}", if (index % 2 == 0) "canary" else "stable")) key(tag) {
                Box(Modifier.background(dashPanel, RoundedCornerShape(8.dp)).padding(8.dp, 4.dp)) { DashText(tag, 12, dashGrey, FontWeight.Medium, 1) }
            }
        }
        DashBar("CPU", index * 37 % 100, accent)
        DashBar("Memory", index * 53 % 100, accent)
    }
}

@Composable
private fun RowScope.DashTile(label: String, value: String, accent: Color) {
    Column(Modifier.weight(1f).background(dashPanel, RoundedCornerShape(10.dp)).padding(10.dp), Arrangement.spacedBy(2.dp)) {
        DashText(value, 16, dashDark, FontWeight.SemiBold, 1)
        DashText(label, 11, accent, FontWeight.Medium, 1)
    }
}

/** Reads the tick itself, so only this runs again each frame. */
@Composable
private fun DashScopedChart(index: Int, tick: IntState, accent: Color) { DashChart(index, tick.intValue, accent) }

@Composable
private fun DashChart(index: Int, t: Int, accent: Color) {
    Row(Modifier.fillMaxWidth().height(64.dp).background(dashPanel, RoundedCornerShape(10.dp)).padding(8.dp), Arrangement.spacedBy(3.dp), Alignment.Bottom) {
        for (i in 0 until 24) {
            val h = 6 + 42 * (0.5 + 0.5 * sin(t * 0.06 + i * 0.45 + index))
            key(i) { Box(Modifier.weight(1f).height(h.dp).background(accent, RoundedCornerShape(2.dp))) }
        }
    }
}

@Composable
private fun DashBar(label: String, percent: Int, accent: Color) {
    Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(10.dp)) {
        DashText(label, 12, dashGrey, maxLines = 1, modifier = Modifier.width(64.dp))
        Box(Modifier.weight(1f).height(8.dp).background(dashPanel, RoundedCornerShape(4.dp))) {
            Box(Modifier.fillMaxWidth(percent / 100f).height(8.dp).background(accent, RoundedCornerShape(4.dp)))
        }
        DashText("$percent%", 12, dashGrey, maxLines = 1, modifier = Modifier.width(40.dp))
    }
}
