package dev.swiftcompose.kt

import androidx.compose.runtime.*
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.*

var rowBodies = 0

/** dashboard (default), dashboardFull or dashboardStill; prints one line per phase: frames and processor time per frame. */
fun main(args: Array<String>) {
    val screen = args.firstOrNull() ?: "dashboard"
    application {
        Window(::exitApplication, WindowState(size = DpSize(430.dp, 900.dp)), title = "Compose Multiplatform") {
            LaunchedEffect(Unit) { measure() }
            when (screen) {
                "dashboardFull" -> DashboardScreen(60, true, true)
                "dashboardStill" -> DashboardScreen(300, false, false)
                else -> DashboardScreen(60, true, false)
            }
        }
    }
}

/** 15 seconds to warm up (Java compiles while it runs), then 10 measured. The whole process, as `ps` counts it. */
private suspend fun measure() {
    fun cpu() = ProcessHandle.current().info().totalCpuDuration().get().toNanos()
    for ((name, seconds) in listOf("warmup" to 15, "measured" to 10)) {
        var frames = 0; val c0 = cpu(); val t0 = System.nanoTime()
        while (System.nanoTime() - t0 < seconds * 1_000_000_000L) withFrameNanos { frames++ }
        println("$name frames=$frames cpums=${"%.2f".format((cpu() - c0) / 1e6 / frames)} percent=${(cpu() - c0) * 100 / (System.nanoTime() - t0)}")
    }
}
