@file:OptIn(kotlinx.cinterop.ExperimentalForeignApi::class)
package dev.swiftcompose.kt

import androidx.compose.animation.core.*
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.*
import androidx.compose.ui.window.ComposeUIViewController
import kotlin.math.roundToLong
import kotlin.time.TimeSource
import kotlinx.cinterop.*
import platform.UIKit.UIViewController
import platform.posix.RUSAGE_SELF
import platform.posix.dlsym
import platform.posix.fflush
import platform.posix.getpid
import platform.posix.getrusage
import platform.posix.rusage
import platform.posix.stdout

var rowBodies = 0
// As Feed.kt and App.kt have them: those files need Android.
val ink = Color(0xFF1D1B20); val soft = Color(0xFF49454F)

@Composable
fun Header() {
    val t = rememberInfiniteTransition()
    val angle = t.animateFloat(0f, 360f, infiniteRepeatable(tween(3000, easing = LinearEasing)))
    Row(Modifier.fillMaxWidth().height(64.dp).background(Color(0xFFF3EDF7)).padding(horizontal = 16.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
        Box(Modifier.graphicsLayer { rotationZ = angle.value }.size(32.dp).background(Color(0xFF6650A4), RoundedCornerShape(8.dp)))
        BasicText("Swift Compose on Android", style = TextStyle(fontSize = 20.sp, fontWeight = FontWeight.SemiBold, color = Color.Black))
    }
}

/** dashboard, dashboardFull or dashboardStill, as desktop-app's Main.kt, or document: then `document` is the file's text. */
fun MiniViewController(screen: String, document: String): UIViewController {
    if (screen == "document") {
        blocks = parseMarkdown(document)
        println("document blocks=${blocks.size} characters=${shownCharacters(blocks)}")
        fflush(stdout)
    }
    return miniViewController(screen)
}

private fun miniViewController(screen: String): UIViewController = ComposeUIViewController {
    LaunchedEffect(Unit) { measure() }
    when (screen) {
        "document" -> Markdown(autoScroll = true)
        "dashboardFull" -> DashboardScreen(60, true, true)
        "dashboardStill" -> DashboardScreen(300, false, false)
        else -> DashboardScreen(60, true, false)
    }
}

private fun cpuSeconds(): Double = memScoped {
    val u = alloc<rusage>(); getrusage(RUSAGE_SELF, u.ptr)
    (u.ru_utime.tv_sec + u.ru_stime.tv_sec).toDouble() + (u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6
}

/** Cycles and instructions of the whole process, in millions: its milliseconds grow when the system slows the processor down, these don't. */
private fun work(): Pair<Double, Double> = memScoped {
    val f = dlsym((-2L).toCPointer<ByteVar>(), "proc_pid_rusage")?.reinterpret<CFunction<(Int, Int, COpaquePointer?) -> Int>>() ?: return@memScoped 0.0 to 0.0
    val v = allocArray<LongVar>(64)       // rusage_info_v4: 16 bytes, then numbers
    if (f(getpid(), 4, v) != 0) 0.0 to 0.0 else v[32] / 1e6 to v[31] / 1e6
}

/** 15 seconds to warm up, then 10 measured: every thread of the process, as SpeedPage.swift counts it. */
private suspend fun measure() {
    for ((name, seconds) in listOf("warmup" to 15, "measured" to 10)) {
        var frames = 0; val w0 = work(); val c0 = cpuSeconds(); val t0 = TimeSource.Monotonic.markNow()
        while (t0.elapsedNow().inWholeMilliseconds < seconds * 1000L) withFrameNanos { frames++ }
        val used = cpuSeconds() - c0; val w1 = work()
        println("$name frames=$frames cpums=${(used * 100_000 / frames).roundToLong() / 100.0} percent=${(used * 100_000 / t0.elapsedNow().inWholeMilliseconds).toInt()} mcycles=${((w1.first - w0.first) * 100 / frames).roundToLong() / 100.0} minstructions=${((w1.second - w0.second) * 100 / frames).roundToLong() / 100.0}")
        fflush(stdout)
    }
}
