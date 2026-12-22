package dev.swiftcompose.kt

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.text.BasicText
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.*
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.unit.*
import androidx.compose.ui.window.*

/** Popups and dialogs in fixed places. Windows.swift is the same screen in Swift. */
@Composable
fun Windows(which: String) {
    CompositionLocalProvider(LocalLayoutDirection provides if (which == "popupRtl") LayoutDirection.Rtl else LayoutDirection.Ltr) {
        Box(Modifier.fillMaxSize().background(Color.White)) {
            if (which.startsWith("popup")) {
                Anchor(Alignment.TopStart, 100.dp)
                Anchor(Alignment.BottomEnd, 260.dp)
                Anchor(Alignment.Center, 420.dp)
            } else Dialog({}, DialogProperties(usePlatformDefaultWidth = which == "dialog")) {
                Box(Modifier.fillMaxWidth().background(Color(0xFFE8DEF8)).padding(24.dp)) {
                    BasicText("A dialog with enough words in it that they need more than one line on a phone.", style = TextStyle(fontSize = 16.sp, color = Color(0xFF1D1B20)))
                }
            }
        }
    }
}
@Composable
fun Anchor(alignment: Alignment, top: Dp) {
    Box(Modifier.padding(start = 120.dp, top = top).size(160.dp, 80.dp).background(Color(0xFF6650A4))) {
        val d = LocalDensity.current
        Popup(alignment, with(d) { IntOffset(10.dp.roundToPx(), 6.dp.roundToPx()) }) { Box(Modifier.size(60.dp, 30.dp).background(Color(0xFFFFD54F))) }
    }
}
