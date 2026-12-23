package dev.swiftcompose.kt

import android.graphics.Bitmap
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.*
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.unit.*

private fun squares() = Bitmap.createBitmap(IntArray(64) { i -> if ((i % 8 + i / 8) % 2 == 0) (0xFF000000.toInt() or (i * 4 shl 16) or (255 - i * 3)) else -1 }, 8, 8, Bitmap.Config.ARGB_8888).asImageBitmap()
private val modes = listOf(BlendMode.Src, BlendMode.Dst, BlendMode.SrcOver, BlendMode.DstOver, BlendMode.SrcIn, BlendMode.DstIn, BlendMode.SrcOut, BlendMode.DstOut, BlendMode.SrcAtop, BlendMode.DstAtop, BlendMode.Xor, BlendMode.Plus, BlendMode.Modulate,
    BlendMode.Screen, BlendMode.Overlay, BlendMode.Darken, BlendMode.Lighten, BlendMode.ColorDodge, BlendMode.ColorBurn, BlendMode.Hardlight, BlendMode.Softlight, BlendMode.Difference, BlendMode.Exclusion, BlendMode.Multiply, BlendMode.Hue, BlendMode.Saturation, BlendMode.Color, BlendMode.Luminosity)

@Composable fun ImagesScreen() {
    val photo = painterResource(R.drawable.photo); val tiny = remember { squares() }
    val filters = listOf(null, ColorFilter.colorMatrix(ColorMatrix().apply { setToSaturation(0f) }), ColorFilter.tint(Color(0xFF7E57C2), BlendMode.Screen), ColorFilter.tint(Color(0xFFFFB74D), BlendMode.Multiply), ColorFilter.lighting(Color(0xFFFFCC80), Color(0xFF001A33)))
    val gap = Arrangement.spacedBy(8.dp); val grey = Color(0xFFE0E0E0)
    Column(Modifier.fillMaxSize().background(Color.White).padding(10.dp), verticalArrangement = gap) {
        Row(horizontalArrangement = gap) { for (s in listOf(ContentScale.Crop, ContentScale.Fit, ContentScale.FillBounds, ContentScale.Inside)) Image(photo, null, Modifier.size(75.dp, 61.dp).background(grey), contentScale = s) }
        Row(horizontalArrangement = gap) { for (a in listOf(Alignment.TopStart, Alignment.CenterEnd, Alignment.BottomCenter)) Image(photo, null, Modifier.size(71.dp, 71.dp).background(grey), alignment = a) }
        Row(horizontalArrangement = gap) {
            Image(painterResource(R.drawable.boat), null, Modifier.size(24.dp)); Image(painterResource(R.drawable.boat), null); Image(painterResource(R.drawable.boat), null, Modifier.size(88.dp)); Image(painterResource(R.drawable.boat), null, Modifier.size(48.dp), colorFilter = ColorFilter.tint(Color(0xFF6650A4)))
        }
        Row(horizontalArrangement = gap) { filters.forEachIndexed { i, f -> Image(photo, null, Modifier.size(60.dp, 44.dp).clip(RoundedCornerShape(12.dp)), contentScale = ContentScale.Crop, alpha = if (i == 0) 0.5f else 1f, colorFilter = f) } }
        Row(horizontalArrangement = gap) {
            Image(tiny, null); Image(tiny, null, Modifier.size(64.dp), filterQuality = FilterQuality.None); Image(tiny, null, Modifier.size(64.dp))
            Canvas(Modifier.size(100.dp, 64.dp)) {
                drawImage(tiny, Offset(3.3.dp.toPx(), 4.7.dp.toPx()))
                drawImage(tiny, IntOffset(2, 2), IntSize(4, 3), IntOffset(20.dp.roundToPx(), 8.dp.roundToPx()), IntSize(40.dp.roundToPx(), 40.dp.roundToPx()), alpha = 0.7f, filterQuality = FilterQuality.None)
            }
        }
        for (r in 0 until 4) Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            for (c in 0 until 7) Canvas(Modifier.size(44.dp, 40.dp)) {
                with(photo) { draw(size) }
                drawCircle(Color(0xCCFF7043), 14.dp.toPx(), Offset(22.dp.toPx(), 20.dp.toPx()), blendMode = modes[r * 7 + c])
            }
        }
    }
}
