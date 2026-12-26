package dev.swiftcompose.kt

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.unit.dp
import androidx.tv.material3.*
import androidx.tv.material3.Card

/** A television's home page. Tv.swift is the same page in Swift. */
private val shelves = List(40) { it }
private val films = List(30) { it }
private val sections = listOf("Home", "Films", "Series", "Live", "Sport", "Library")

@Composable
fun TvPage() {
    MaterialTheme(colorScheme = darkColorScheme()) {
        Surface(Modifier.fillMaxSize(), shape = RectangleShape) {
            Column {
                Sections()
                LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(vertical = 16.dp), verticalArrangement = Arrangement.spacedBy(20.dp)) {
                    items(shelves, key = { it }) { Shelf(it) }
                }
            }
        }
    }
}

@Composable
private fun Sections() {
    var selected by remember { mutableStateOf(0) }
    val first = remember { FocusRequester() }
    TabRow(selected, Modifier.padding(horizontal = 32.dp, vertical = 16.dp)) {
        sections.forEachIndexed { i, name ->
            key(i) {
                Tab(i == selected, { selected = i; android.util.Log.i("TVFOCUS", name) }, if (i == 0) Modifier.focusRequester(first) else Modifier) {
                    Text(name, Modifier.padding(horizontal = 16.dp, vertical = 6.dp), style = MaterialTheme.typography.labelLarge)
                }
            }
        }
    }
    LaunchedEffect(Unit) { first.requestFocus() }
}

@Composable
private fun Shelf(shelf: Int) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text("Shelf $shelf", Modifier.padding(horizontal = 32.dp), style = MaterialTheme.typography.titleLarge)
        LazyRow(Modifier.fillMaxWidth(), contentPadding = PaddingValues(horizontal = 32.dp, vertical = 12.dp), horizontalArrangement = Arrangement.spacedBy(20.dp)) {
            items(films, key = { it }) { Film(shelf, it) }
        }
    }
}

@Composable
private fun Film(shelf: Int, film: Int) {
    val colors = gradients[(shelf + film) % 4]
    rowBodies += 1
    StandardCardContainer({ source ->
        Card({}, Modifier.onFocusChanged { if (it.isFocused) android.util.Log.i("TVFOCUS", "shelf $shelf film $film") }, glow = CardDefaults.glow(focusedGlow = Glow(colors[0], 12.dp)), interactionSource = source) {
            Box(Modifier.size(160.dp, 90.dp).background(Brush.linearGradient(colors)))
        }
    }, { Text("Film $film", Modifier.padding(top = 8.dp), maxLines = 1) }, Modifier.width(160.dp), { Text("${1980 + film} · ${80 + shelf + film} min", maxLines = 1) })
}
