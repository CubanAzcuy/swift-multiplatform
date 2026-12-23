package dev.swiftcompose.kt

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.*
import androidx.compose.ui.text.style.*
import androidx.compose.ui.unit.*

/** Material's text styles, and what a paragraph can look like. Material.swift is the same in Swift. */
@Composable
fun TypeScreen() = MaterialTheme(lightColorScheme()) {
    val t = MaterialTheme.typography; val long = "The quick brown fox jumps over the lazy dog while the five boxing wizards jump quickly over it again."
    Column(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.surface).safeDrawingPadding().padding(horizontal = 16.dp)) {
        Text("displaySmall", style = t.displaySmall)
        Text("headlineLarge", style = t.headlineLarge)
        Text("headlineMedium", style = t.headlineMedium)
        Text("headlineSmall", style = t.headlineSmall)
        Text("titleLarge", style = t.titleLarge)
        Text("titleMedium", style = t.titleMedium)
        Text("titleSmall", style = t.titleSmall)
        Text("bodyLarge", style = t.bodyLarge)
        Text("bodyMedium", style = t.bodyMedium)
        Text("bodySmall", style = t.bodySmall)
        Text("labelLarge", style = t.labelLarge)
        Text("labelMedium", style = t.labelMedium)
        Text("labelSmall", style = t.labelSmall)
        Text(long, style = t.bodyLarge)
        Text(long, style = t.bodyMedium, textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
        Text(long, style = t.bodySmall, textAlign = TextAlign.End)
        Text(long, style = t.bodySmall, textAlign = TextAlign.Justify)
        Text("Centred", textAlign = TextAlign.Center, modifier = Modifier.width(200.dp).background(MaterialTheme.colorScheme.primaryContainer))
        Text("Underlined, em spacing", textDecoration = TextDecoration.Underline, letterSpacing = 0.1.em)
        Text("Struck through", textDecoration = TextDecoration.LineThrough, lineHeight = 14.sp, onTextLayout = { android.util.Log.i("Swift", "TIGHT ${it.size} top ${it.getLineTop(0)} base ${it.firstBaseline} bottom ${it.getLineBottom(0)}") })
        Text("Cut off because it is far too long for a single line of text, so it ends in dots", maxLines = 1, overflow = TextOverflow.Ellipsis)
        Text(long, maxLines = 2, overflow = TextOverflow.Ellipsis, style = t.titleSmall)
    }
}

/** Material's components, at rest. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MaterialScreen() = MaterialTheme(lightColorScheme()) {
    Column(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.surface), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        TopAppBar(title = { Text("Top app bar") }, navigationIcon = { Box(Modifier.size(48.dp).padding(12.dp).background(LocalContentColor.current)) }, actions = { Box(Modifier.size(48.dp).padding(12.dp).background(LocalContentColor.current)) })
        Row(Modifier.padding(horizontal = 16.dp), Arrangement.spacedBy(16.dp)) {
            for (p in listOf(0f, 0.1f, 0.5f, 0.9f, 1f)) CircularProgressIndicator({ p })
        }
        for (on in listOf(true, false)) Row(Modifier.padding(horizontal = 16.dp), Arrangement.spacedBy(8.dp)) {
            Button({}, enabled = on) { Text("Filled") }; FilledTonalButton({}, enabled = on) { Text("Tonal") }; ElevatedButton({}, enabled = on) { Text("Raised") }
        }
        for (on in listOf(true, false)) Row(Modifier.padding(horizontal = 16.dp), Arrangement.spacedBy(8.dp)) {
            OutlinedButton({}, enabled = on) { Text("Outlined") }; TextButton({}, enabled = on) { Text("Text") }
            for (c in listOf(true, false)) Switch(c, {}, enabled = on)
        }
        for (on in listOf(true, false)) Row(Modifier.padding(horizontal = 16.dp)) {
            for (c in listOf(true, false)) Checkbox(c, {}, enabled = on)
            TriStateCheckbox(androidx.compose.ui.state.ToggleableState.Indeterminate, {}, enabled = on)
            for (c in listOf(true, false)) RadioButton(c, {}, enabled = on)
        }
        HorizontalDivider()
        Row(Modifier.padding(horizontal = 16.dp).height(90.dp), Arrangement.spacedBy(12.dp)) {
            androidx.compose.material3.Card { Text("Filled card", Modifier.padding(12.dp)) }; ElevatedCard { Text("Raised", Modifier.padding(12.dp)) }; VerticalDivider(); OutlinedCard({}) { Text("Outlined", Modifier.padding(12.dp)) }
        }
        Surface(Modifier.padding(horizontal = 16.dp), MaterialTheme.shapes.large, tonalElevation = 3.dp, shadowElevation = 6.dp) { Text("Surface, 3 dp of tint and 6 of shadow", Modifier.padding(12.dp)) }
    }
}
