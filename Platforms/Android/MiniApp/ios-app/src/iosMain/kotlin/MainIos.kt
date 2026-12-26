@file:OptIn(kotlinx.cinterop.ExperimentalForeignApi::class)
package dev.swiftcompose.kt

import androidx.compose.runtime.*
import androidx.compose.ui.window.ComposeUIViewController
import kotlin.math.roundToLong
import kotlin.time.TimeSource
import kotlinx.cinterop.alloc
import kotlinx.cinterop.memScoped
import kotlinx.cinterop.ptr
import platform.UIKit.UIViewController
import platform.posix.RUSAGE_SELF
import platform.posix.fflush
import platform.posix.getrusage
import platform.posix.rusage
import platform.posix.stdout

var rowBodies = 0

/** dashboard, dashboardFull or dashboardStill, as desktop-app's Main.kt. */
fun MiniViewController(screen: String): UIViewController = ComposeUIViewController {
    LaunchedEffect(Unit) { measure() }
    when (screen) {
        "dashboardFull" -> DashboardScreen(60, true, true)
        "dashboardStill" -> DashboardScreen(300, false, false)
        else -> DashboardScreen(60, true, false)
    }
}

private fun cpuSeconds(): Double = memScoped {
    val u = alloc<rusage>(); getrusage(RUSAGE_SELF, u.ptr)
    (u.ru_utime.tv_sec + u.ru_stime.tv_sec).toDouble() + (u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6
}

/** 15 seconds to warm up, then 10 measured: every thread of the process, as SpeedPage.swift counts it. */
private suspend fun measure() {
    for ((name, seconds) in listOf("warmup" to 15, "measured" to 10)) {
        var frames = 0; val c0 = cpuSeconds(); val t0 = TimeSource.Monotonic.markNow()
        while (t0.elapsedNow().inWholeMilliseconds < seconds * 1000L) withFrameNanos { frames++ }
        val used = cpuSeconds() - c0
        println("$name frames=$frames cpums=${(used * 100_000 / frames).roundToLong() / 100.0} percent=${(used * 100_000 / t0.elapsedNow().inWholeMilliseconds).toInt()}")
        fflush(stdout)
    }
}
