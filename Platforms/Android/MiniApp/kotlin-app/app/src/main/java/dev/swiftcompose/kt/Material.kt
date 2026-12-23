package dev.swiftcompose.kt

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.*
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.*
import androidx.compose.ui.draw.*
import androidx.compose.ui.geometry.*
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.Stroke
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
        Text("Struck through", textDecoration = TextDecoration.LineThrough, lineHeight = 14.sp)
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

/** Shadows, shapes and outlines. */
@Composable
fun ShadowScreen() = MaterialTheme(lightColorScheme()) {
    val paper = Color.White; val violet = Color(0xFF6750A4); val red = Color(0xFFD32F2F)
    Column(Modifier.fillMaxSize().background(Color(0xFFF3EDF7)).safeDrawingPadding().padding(24.dp), Arrangement.spacedBy(28.dp)) {
        Spacer(Modifier.height(24.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(24.dp)) { for (e in listOf(0, 1, 3, 6, 8, 12)) Box(Modifier.size(36.dp).shadow(e.dp, RoundedCornerShape(8.dp)).background(paper)) }
        Row(horizontalArrangement = Arrangement.spacedBy(24.dp)) {
            Box(Modifier.size(56.dp).shadow(8.dp).background(paper))
            Box(Modifier.size(56.dp).shadow(8.dp, CircleShape).background(paper))
            Box(Modifier.size(56.dp).shadow(8.dp, RoundedCornerShape(16.dp), ambientColor = violet, spotColor = violet).background(paper))
            Box(Modifier.size(56.dp).shadow(8.dp, RoundedCornerShape(16.dp), clip = false, spotColor = red).background(paper, RoundedCornerShape(16.dp)))
        }
        Row(horizontalArrangement = Arrangement.spacedBy(24.dp)) {
            val top = RoundedCornerShape(20.dp, 20.dp, 0.dp, 0.dp); val cut = CutCornerShape(12.dp)
            Box(Modifier.size(56.dp).shadow(6.dp, top).background(paper)); Box(Modifier.size(56.dp).background(violet, top)); Box(Modifier.size(56.dp).clip(top).background(red))
            Box(Modifier.size(56.dp).shadow(6.dp, cut).background(paper)); Box(Modifier.size(56.dp).border(2.dp, violet, top))
        }
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) { for (e in listOf(0, 1, 3, 6, 8, 12)) Surface(shape = RoundedCornerShape(8.dp), tonalElevation = e.dp, shadowElevation = e.dp) { Box(Modifier.size(40.dp)) } }
        Canvas(Modifier.fillMaxWidth().height(80.dp)) {
            fun at(x: Int, y: Int) = Offset(x.dp.toPx(), y.dp.toPx())
            fun size(w: Int, h: Int) = Size(w.dp.toPx(), h.dp.toPx())
            val line = Stroke(4.dp.toPx())
            drawRect(violet, at(4, 4), size(50, 50), style = line)
            drawRoundRect(red, at(70, 4), size(50, 50), CornerRadius(12.dp.toPx()), line)
            drawCircle(violet, 24.dp.toPx(), at(160, 29), style = line)
            drawArc(red, 30f, 250f, true, at(200, 4), size(50, 50))
            drawArc(violet, 0f, 0f, false, at(260, 4), size(50, 50), style = line)
            drawArc(violet, 200f, 140f, false, at(260, 4), size(50, 70), style = line)
        }
    }
}

/** Material 3 Expressive's buttons. */
@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
fun ExpressiveScreen() = MaterialExpressiveTheme {
    Column(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.surface).safeDrawingPadding().padding(16.dp), Arrangement.spacedBy(12.dp)) {
        Spacer(Modifier.height(24.dp))
        for (h in listOf(ButtonDefaults.ExtraSmallContainerHeight, ButtonDefaults.MinHeight, ButtonDefaults.MediumContainerHeight, ButtonDefaults.LargeContainerHeight, ButtonDefaults.ExtraLargeContainerHeight))
            Button({}, ButtonDefaults.shapesFor(h), Modifier.heightIn(h), contentPadding = ButtonDefaults.contentPaddingFor(h)) { Text("Label", style = ButtonDefaults.textStyleFor(h)) }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            FilledTonalButton({}, ButtonDefaults.shapes()) { Text("Tonal") }; OutlinedButton({}, ButtonDefaults.shapes()) { Text("Outlined") }
            ElevatedButton({}, ButtonDefaults.shapes(shape = ButtonDefaults.squareShape)) { Text("Raised") }; TextButton({}, ButtonDefaults.shapes()) { Text("Text") }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            val c = MaterialTheme.colorScheme
            Box(Modifier.size(56.dp).background(c.primaryContainer)) { Text("A", color = c.onPrimaryContainer) }
            Box(Modifier.size(56.dp, 40.dp).background(c.tertiaryContainer, RoundedCornerShape(30.dp, 0.dp, 20.dp, 5.dp))) { Text("B", color = c.onTertiaryContainer) }
            Box(Modifier.size(56.dp, 40.dp).background(c.secondaryContainer, RoundedCornerShape(30.dp, 8.dp, 20.dp, 30.dp))) { Text("C", color = c.onSecondaryContainer) }
        }
    }
}

val heart = androidx.compose.ui.graphics.vector.ImageVector.Builder("heart", 24.dp, 24.dp, 24f, 24f)
    .addPath(androidx.compose.ui.graphics.vector.addPathNodes("M12 21.35l-1.45-1.32C5.4 15.36 2 12.28 2 8.5 2 5.42 4.42 3 7.5 3c1.74 0 3.41.81 4.5 2.09C13.09 3.81 14.76 3 16.5 3 19.58 3 22 5.42 22 8.5c0 3.78-3.4 6.86-8.55 11.54L12 21.35z"), fill = androidx.compose.ui.graphics.SolidColor(Color.Black)).build()

/** Icons, and every kind of icon button: as it is, disabled, off, on, and off and on disabled. */
@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
fun IconsScreen() = MaterialTheme {
    Column(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.surface).safeDrawingPadding().padding(16.dp), Arrangement.spacedBy(8.dp)) {
        Spacer(Modifier.height(24.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) { for (s in listOf(16, 24, 33, 48)) Icon(heart, null, Modifier.size(s.dp), MaterialTheme.colorScheme.primary); Icon(heart, "Heart") }
        Row { IconButton({}) { H() }; IconButton({}, enabled = false) { H() }; for (i in 0..3) IconToggleButton(i % 2 == 1, {}, enabled = i < 2) { H() } }
        Row { FilledIconButton({}) { H() }; FilledIconButton({}, enabled = false) { H() }; for (i in 0..3) FilledIconToggleButton(i % 2 == 1, {}, enabled = i < 2) { H() } }
        Row { FilledTonalIconButton({}) { H() }; FilledTonalIconButton({}, enabled = false) { H() }; for (i in 0..3) FilledTonalIconToggleButton(i % 2 == 1, {}, enabled = i < 2) { H() } }
        Row { OutlinedIconButton({}) { H() }; OutlinedIconButton({}, enabled = false) { H() }; for (i in 0..3) OutlinedIconToggleButton(i % 2 == 1, {}, enabled = i < 2, colors = IconButtonDefaults.outlinedIconToggleButtonVibrantColors()) { H() } }
        Row { for (on in listOf(false, true)) {
            val shapes = IconButtonDefaults.toggleableShapes(checkedShape = IconButtonDefaults.smallSquareShape)
            IconToggleButton(on, {}, shapes) { H() }; FilledIconToggleButton(on, {}, shapes) { H() }; OutlinedIconToggleButton(on, {}, shapes) { H() }
        } }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            FilledIconButton({}, IconButtonDefaults.shapes(shape = IconButtonDefaults.extraSmallSquareShape), Modifier.size(IconButtonDefaults.extraSmallContainerSize(IconButtonDefaults.IconButtonWidthOption.Narrow))) { H(IconButtonDefaults.extraSmallIconSize) }
            FilledIconButton({}, IconButtonDefaults.shapes(), Modifier.size(IconButtonDefaults.mediumContainerSize(IconButtonDefaults.IconButtonWidthOption.Wide))) { H(IconButtonDefaults.mediumIconSize) }
            FilledTonalIconButton({}, IconButtonDefaults.shapes(shape = IconButtonDefaults.largeSquareShape), Modifier.size(IconButtonDefaults.largeContainerSize())) { H(IconButtonDefaults.largeIconSize) }
        }
        OutlinedIconButton({}, IconButtonDefaults.shapes(), Modifier.size(IconButtonDefaults.extraLargeContainerSize(IconButtonDefaults.IconButtonWidthOption.Wide))) { H(IconButtonDefaults.extraLargeIconSize) }
    }
}
@Composable fun H(size: androidx.compose.ui.unit.Dp = 24.dp) = Icon(heart, null, Modifier.size(size))

/** A scaffold with its bars, and every floating button. */
@OptIn(ExperimentalMaterial3ExpressiveApi::class, ExperimentalMaterial3Api::class)
@Composable
fun BarsScreen() = MaterialTheme {
    Scaffold(topBar = { TopAppBar({ Text("Title") }, navigationIcon = { IconButton({}) { H() } }) }, bottomBar = {
        NavigationBar { for (i in 0..3) NavigationBarItem(i == 1, {}, { H() }, enabled = i < 3, label = { Text("Place $i") }) }
    }, floatingActionButton = { FloatingActionButton({}) { H() } }) { padding ->
        Column(Modifier.padding(padding).padding(16.dp), Arrangement.spacedBy(12.dp)) {
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                SmallFloatingActionButton({}) { H() }; MediumFloatingActionButton({}) { H(FloatingActionButtonDefaults.MediumIconSize) }
                LargeFloatingActionButton({}) { H(FloatingActionButtonDefaults.LargeIconSize) }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                ExtendedFloatingActionButton({ Text("Open") }, { H() }, {}); ExtendedFloatingActionButton({ Text("Shut") }, { H() }, {}, expanded = false)
                ExtendedFloatingActionButton({}) { Text("Plain") }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) { SmallExtendedFloatingActionButton({ Text("Small") }, { H() }, {}); MediumExtendedFloatingActionButton({ Text("Medium") }, { H(28.dp) }, {}) }
            LargeExtendedFloatingActionButton({ Text("Large") }, { H(36.dp) }, {})
            NavigationBar(windowInsets = WindowInsets(0)) { for (i in 0..2) NavigationBarItem(i == 0, {}, { H() }, label = { Text("Short") }, alwaysShowLabel = false) }
            NavigationBar(windowInsets = WindowInsets(0)) { for (i in 0..2) NavigationBarItem(i == 2, {}, { H() }) }
        }
    }
}

/** Tab rows, badges and snackbars. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun TabsScreen() = MaterialTheme {
    Column(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.surface).padding(top = 100.dp), Arrangement.spacedBy(12.dp)) {
        PrimaryTabRow(1) { listOf("One", "The second", "Three").forEachIndexed { i, t -> Tab(i == 1, {}, text = { Text(t) }) } }
        PrimaryTabRow(0) { listOf("One", "Two", "Three", "Four").forEachIndexed { i, t -> Tab(i == 0, {}, text = { Text(t) }, icon = { BadgedBox({ if (i == 1) Badge { Text("12") } else if (i == 2) Badge() }) { H() } }) } }
        SecondaryTabRow(2) { listOf("One", "Two", "Three").forEachIndexed { i, t -> LeadingIconTab(i == 2, {}, { Text(t) }, { H() }) } }
        PrimaryScrollableTabRow(0) { listOf("One", "A longer second", "Three", "Four", "Five").forEachIndexed { i, t -> Tab(i == 0, {}, text = { Text(t) }) } }
        SecondaryScrollableTabRow(1, edgePadding = 0.dp) { listOf("One", "A longer second", "Three", "Four", "Five").forEachIndexed { i, t -> Tab(i == 1, {}, text = { Text(t) }) } }
        Snackbar(Modifier.padding(horizontal = 12.dp)) { Text("Only a message") }
        Snackbar(Modifier.padding(horizontal = 12.dp), action = { TextButton({}, colors = ButtonDefaults.textButtonColors(contentColor = SnackbarDefaults.actionColor)) { Text("Undo") } }) { Text("One message was deleted") }
        Snackbar(Modifier.padding(horizontal = 12.dp), action = { TextButton({}, colors = ButtonDefaults.textButtonColors(contentColor = SnackbarDefaults.actionColor)) { Text("Undo") } }, dismissAction = { IconButton({}) { H() } }) { Text("A message that needs two lines because it goes on for quite a while") }
        Snackbar(Modifier.padding(horizontal = 12.dp), action = { TextButton({}, colors = ButtonDefaults.textButtonColors(contentColor = SnackbarDefaults.actionColor)) { Text("A long action") } }, actionOnNewLine = true) { Text("The action has its own line here") }
    }
}

/** Sliders and every kind of chip. */
@OptIn(ExperimentalMaterial3Api::class, ExperimentalMaterial3ExpressiveApi::class)
@Composable
fun ChipsScreen() = MaterialTheme {
    Column(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.surface).padding(16.dp, 100.dp, 16.dp, 0.dp), Arrangement.spacedBy(8.dp)) {
        Slider(value = 0.3f, onValueChange = { _ -> }); Slider(value = 0f, onValueChange = { _ -> }); Slider(value = 1f, onValueChange = { _ -> })
        Slider(value = 4f, onValueChange = { _ -> }, valueRange = 0f..10f, steps = 9); Slider(value = 0.6f, onValueChange = { _ -> }, enabled = false)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) { AssistChip(onClick = {}, label = { Text("Assist") }); AssistChip(onClick = {}, label = { Text("Icons") }, leadingIcon = { H(18.dp) }, trailingIcon = { H(18.dp) }); AssistChip(onClick = {}, label = { Text("Off") }, enabled = false, leadingIcon = { H(18.dp) }) }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) { ElevatedAssistChip(onClick = {}, label = { Text("Assist") }); ElevatedAssistChip(onClick = {}, label = { Text("Icons") }, leadingIcon = { H(18.dp) }, trailingIcon = { H(18.dp) }); ElevatedAssistChip(onClick = {}, label = { Text("Off") }, enabled = false, leadingIcon = { H(18.dp) }) }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) { SuggestionChip(onClick = {}, label = { Text("Suggestion") }); SuggestionChip(onClick = {}, label = { Text("Icon") }, icon = { H(18.dp) }); SuggestionChip(onClick = {}, label = { Text("Off") }, enabled = false) }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) { ElevatedSuggestionChip(onClick = {}, label = { Text("Suggestion") }); ElevatedSuggestionChip(onClick = {}, label = { Text("Icon") }, icon = { H(18.dp) }); ElevatedSuggestionChip(onClick = {}, label = { Text("Off") }, enabled = false) }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) { FilterChip(selected = false, onClick = {}, label = { Text("No") }); FilterChip(selected = true, onClick = {}, label = { Text("Yes") }, leadingIcon = { H(18.dp) }); FilterChip(selected = true, onClick = {}, label = { Text("Off") }, enabled = false, trailingIcon = { H(18.dp) }) }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) { FilterChip(selected = false, onClick = {}, label = { Text("No") }, shapes = FilterChipDefaults.shapes()); FilterChip(selected = true, onClick = {}, label = { Text("Yes") }, shapes = FilterChipDefaults.shapes(), leadingIcon = { H(18.dp) }); FilterChip(selected = true, onClick = {}, label = { Text("Off") }, shapes = FilterChipDefaults.shapes(), enabled = false, trailingIcon = { H(18.dp) }) }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) { ElevatedFilterChip(selected = false, onClick = {}, label = { Text("No") }); ElevatedFilterChip(selected = true, onClick = {}, label = { Text("Yes") }, leadingIcon = { H(18.dp) }); ElevatedFilterChip(selected = true, onClick = {}, label = { Text("Off") }, enabled = false, trailingIcon = { H(18.dp) }) }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) { ElevatedFilterChip(selected = false, onClick = {}, label = { Text("No") }, shapes = FilterChipDefaults.shapes()); ElevatedFilterChip(selected = true, onClick = {}, label = { Text("Yes") }, shapes = FilterChipDefaults.shapes(), leadingIcon = { H(18.dp) }); ElevatedFilterChip(selected = true, onClick = {}, label = { Text("Off") }, shapes = FilterChipDefaults.shapes(), enabled = false, trailingIcon = { H(18.dp) }) }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) { InputChip(selected = false, onClick = {}, label = { Text("No") }); InputChip(selected = true, onClick = {}, label = { Text("Avatar") }, avatar = { H(24.dp) }, trailingIcon = { H(18.dp) }); InputChip(selected = false, onClick = {}, label = { Text("Icon") }, leadingIcon = { H(18.dp) }) }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) { InputChip(selected = false, onClick = {}, label = { Text("No") }, shapes = InputChipDefaults.shapes()); InputChip(selected = true, onClick = {}, label = { Text("Avatar") }, shapes = InputChipDefaults.shapes(), avatar = { H(24.dp) }, trailingIcon = { H(18.dp) }); InputChip(selected = false, onClick = {}, label = { Text("Icon") }, shapes = InputChipDefaults.shapes(), leadingIcon = { H(18.dp) }) }
    }
}

/** Rows of a list: before and after Material 3 Expressive, chosen, off and joined. */
@Suppress("DEPRECATION")
@OptIn(ExperimentalMaterial3Api::class, ExperimentalMaterial3ExpressiveApi::class)
@Composable
fun RowsScreen() = MaterialTheme {
    Column(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.surface).padding(8.dp, 100.dp, 8.dp, 0.dp), Arrangement.spacedBy(2.dp)) {
        ListItem(headlineContent = { Text("One line, old") })
        ListItem(headlineContent = { Text("Three lines, old") }, overlineContent = { Text("Overline") }, supportingContent = { Text("Supporting text that is long enough that it needs a second line to be shown in full here") }, leadingContent = { H(24.dp) }, trailingContent = { Text("100+") })
        ListItem { Text("One line") }
        ListItem(leadingContent = { H(24.dp) }, trailingContent = { Text("100+") }) { Text("Icon and text") }
        ListItem(onClick = {}, leadingContent = { H(24.dp) }, supportingContent = { Text("Supporting text") }) { Text("Two lines") }
        ListItem(onClick = {}, leadingContent = { H(24.dp) }, trailingContent = { Text("100+") }, overlineContent = { Text("Overline") }, supportingContent = { Text("Supporting text that is long enough that it needs a second line to be shown in full here") }) { Text("Three lines") }
        ListItem(selected = true, onClick = {}, leadingContent = { H(24.dp) }, trailingContent = { Text("100+") }, supportingContent = { Text("Supporting text") }) { Text("Selected") }
        ListItem(checked = false, onCheckedChange = { _ -> }, enabled = false, leadingContent = { H(24.dp) }, trailingContent = { Text("100+") }, supportingContent = { Text("Supporting text") }) { Text("Off") }
        SegmentedListItem(onClick = {}, shapes = ListItemDefaults.segmentedShapes(index = 0, count = 3), leadingContent = { H(24.dp) }, colors = ListItemDefaults.segmentedColors(containerColor = MaterialTheme.colorScheme.surfaceContainerHigh)) { Text("Part 1") }
        SegmentedListItem(onClick = {}, shapes = ListItemDefaults.segmentedShapes(index = 1, count = 3), leadingContent = { H(24.dp) }, colors = ListItemDefaults.segmentedColors(containerColor = MaterialTheme.colorScheme.surfaceContainerHigh)) { Text("Part 2") }
        SegmentedListItem(onClick = {}, shapes = ListItemDefaults.segmentedShapes(index = 2, count = 3), leadingContent = { H(24.dp) }, colors = ListItemDefaults.segmentedColors(containerColor = MaterialTheme.colorScheme.surfaceContainerHigh)) { Text("Part 3") }
    }
}

/** Text fields, filled and outlined. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun InputsScreen() = MaterialTheme {
    Column(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.surface).padding(8.dp, 100.dp, 8.dp, 0.dp), Arrangement.spacedBy(8.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            TextField(value = "", onValueChange = {}, modifier = Modifier.weight(1f), label = { Text("Label") })
            TextField(value = "Text", onValueChange = {}, modifier = Modifier.weight(1f), label = { Text("Label") })
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            TextField(value = "", onValueChange = {}, modifier = Modifier.weight(1f), label = { Text("Label") }, leadingIcon = { H(24.dp) }, trailingIcon = { H(24.dp) })
            TextField(value = "Text", onValueChange = {}, modifier = Modifier.weight(1f), label = { Text("Label") }, leadingIcon = { H(24.dp) }, trailingIcon = { H(24.dp) })
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            TextField(value = "", onValueChange = {}, modifier = Modifier.weight(1f), placeholder = { Text("Hint") }, prefix = { Text("\$") }, suffix = { Text("kg") }, supportingText = { Text("Help") })
            TextField(value = "Wrong", onValueChange = {}, modifier = Modifier.weight(1f), label = { Text("Label") }, supportingText = { Text("Try again") }, isError = true)
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            TextField(value = "Off", onValueChange = {}, modifier = Modifier.weight(1f), enabled = false, label = { Text("Label") }, leadingIcon = { H(24.dp) }, supportingText = { Text("Help") })
            TextField(value = "One", onValueChange = {}, modifier = Modifier.weight(1f), singleLine = true)
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            OutlinedTextField(value = "", onValueChange = {}, modifier = Modifier.weight(1f), label = { Text("Label") })
            OutlinedTextField(value = "Text", onValueChange = {}, modifier = Modifier.weight(1f), label = { Text("Label") })
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            OutlinedTextField(value = "", onValueChange = {}, modifier = Modifier.weight(1f), label = { Text("Label") }, leadingIcon = { H(24.dp) }, trailingIcon = { H(24.dp) })
            OutlinedTextField(value = "Text", onValueChange = {}, modifier = Modifier.weight(1f), label = { Text("Label") }, leadingIcon = { H(24.dp) }, trailingIcon = { H(24.dp) })
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            OutlinedTextField(value = "", onValueChange = {}, modifier = Modifier.weight(1f), placeholder = { Text("Hint") }, prefix = { Text("\$") }, suffix = { Text("kg") }, supportingText = { Text("Help") })
            OutlinedTextField(value = "Wrong", onValueChange = {}, modifier = Modifier.weight(1f), label = { Text("Label") }, supportingText = { Text("Try again") }, isError = true)
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            OutlinedTextField(value = "Off", onValueChange = {}, modifier = Modifier.weight(1f), enabled = false, label = { Text("Label") }, leadingIcon = { H(24.dp) }, supportingText = { Text("Help") })
            OutlinedTextField(value = "One", onValueChange = {}, modifier = Modifier.weight(1f), singleLine = true)
        }
    }
}

/** Toggle buttons, button groups and an open menu. */
@OptIn(ExperimentalMaterial3Api::class, ExperimentalMaterial3ExpressiveApi::class)
@Composable
fun GroupsScreen() = MaterialTheme {
    Column(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.surface).padding(8.dp, 60.dp, 8.dp, 0.dp), Arrangement.spacedBy(4.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        ToggleButton(checked = false, onCheckedChange = {}) { Text("Ab") }
        ToggleButton(checked = true, onCheckedChange = {}) { Text("Ab") }
        ToggleButton(checked = true, onCheckedChange = {}, enabled = false) { Text("Ab") }
        ToggleButton(checked = false, onCheckedChange = {}, enabled = false) { Text("Ab") }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        ElevatedToggleButton(checked = false, onCheckedChange = {}) { Text("Ab") }
        ElevatedToggleButton(checked = true, onCheckedChange = {}) { Text("Ab") }
        ElevatedToggleButton(checked = true, onCheckedChange = {}, enabled = false) { Text("Ab") }
        ElevatedToggleButton(checked = false, onCheckedChange = {}, enabled = false) { Text("Ab") }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        FilledTonalToggleButton(checked = false, onCheckedChange = {}) { Text("Ab") }
        FilledTonalToggleButton(checked = true, onCheckedChange = {}) { Text("Ab") }
        FilledTonalToggleButton(checked = true, onCheckedChange = {}, enabled = false) { Text("Ab") }
        FilledTonalToggleButton(checked = false, onCheckedChange = {}, enabled = false) { Text("Ab") }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        OutlinedToggleButton(checked = false, onCheckedChange = {}) { Text("Ab") }
        OutlinedToggleButton(checked = true, onCheckedChange = {}) { Text("Ab") }
        OutlinedToggleButton(checked = true, onCheckedChange = {}, enabled = false) { Text("Ab") }
        OutlinedToggleButton(checked = false, onCheckedChange = {}, enabled = false) { Text("Ab") }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        ToggleButton(checked = false, onCheckedChange = {}, buttonSize = ToggleButtonSize.ExtraSmall, icon = { H(24.dp) }) { Text("Ab") }
        ToggleButton(checked = true, onCheckedChange = {}, buttonSize = ToggleButtonSize.ExtraSmall, icon = { H(24.dp) }) { Text("Ab") }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        ToggleButton(checked = false, onCheckedChange = {}, buttonSize = ToggleButtonSize.Medium, icon = { H(24.dp) }) { Text("Ab") }
        ToggleButton(checked = true, onCheckedChange = {}, buttonSize = ToggleButtonSize.Medium, icon = { H(24.dp) }) { Text("Ab") }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        ToggleButton(checked = false, onCheckedChange = {}, buttonSize = ToggleButtonSize.Large, icon = { H(24.dp) }) { Text("Ab") }
        ToggleButton(checked = true, onCheckedChange = {}, buttonSize = ToggleButtonSize.Large, icon = { H(24.dp) }) { Text("Ab") }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        ToggleButton(checked = false, onCheckedChange = {}, shapes = ButtonGroupDefaults.connectedLeadingButtonShapes()) { Text("Leading") }
        ToggleButton(checked = true, onCheckedChange = {}, shapes = ButtonGroupDefaults.connectedMiddleButtonShapes()) { Text("Middle") }
        ToggleButton(checked = false, onCheckedChange = {}, shapes = ButtonGroupDefaults.connectedMiddleButtonShapes()) { Text("Middle") }
        ToggleButton(checked = false, onCheckedChange = {}, shapes = ButtonGroupDefaults.connectedTrailingButtonShapes()) { Text("Trailing") }
        }
        ButtonGroup(overflowIndicator = { ButtonGroupDefaults.OverflowIndicator(it) }) { 
        clickableItem(onClick = {}, label = "One")
        toggleableItem(checked = true, label = "Two", onCheckedChange = {}, icon = { H(18.dp) })
        toggleableItem(checked = false, label = "Three", onCheckedChange = {})
        clickableItem(onClick = {}, label = "Four")
        }
        ButtonGroup(overflowIndicator = { ButtonGroupDefaults.OverflowIndicator(it) }) { 
        clickableItem(onClick = {}, label = "One")
        toggleableItem(checked = true, label = "Two", onCheckedChange = {}, icon = { H(18.dp) })
        toggleableItem(checked = false, label = "A longer label", onCheckedChange = {})
        clickableItem(onClick = {}, label = "Four")
        }
        Box {
        Button(onClick = {}) { Text("Menu") }
        DropdownMenu(expanded = true, onDismissRequest = {}) {
            DropdownMenuItem(text = { Text("Edit") }, onClick = {}, leadingIcon = { H(24.dp) })
            DropdownMenuItem(text = { Text("Settings and more") }, onClick = {}, trailingIcon = { H(24.dp) })
            DropdownMenuItem(text = { Text("Off") }, onClick = {}, enabled = false)
        }
        }
    }
}

/** Progress indicators standing still, and Material's shapes. */
@OptIn(ExperimentalMaterial3Api::class, ExperimentalMaterial3ExpressiveApi::class)
@Composable
fun ProgressScreen() = MaterialTheme {
    Column(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.surface).padding(8.dp, 100.dp, 8.dp, 0.dp), Arrangement.spacedBy(6.dp)) {
        LinearProgressIndicator(progress = { 0f })
        LinearProgressIndicator(progress = { 0.05f })
        LinearProgressIndicator(progress = { 0.4f })
        LinearProgressIndicator(progress = { 0.97f })
        LinearProgressIndicator(progress = { 1f })
        LinearWavyProgressIndicator(progress = { 0f }, waveSpeed = 0.dp)
        LinearWavyProgressIndicator(progress = { 0.05f }, waveSpeed = 0.dp)
        LinearWavyProgressIndicator(progress = { 0.4f }, waveSpeed = 0.dp)
        LinearWavyProgressIndicator(progress = { 0.8f }, waveSpeed = 0.dp)
        LinearWavyProgressIndicator(progress = { 0.97f }, waveSpeed = 0.dp)
        LinearWavyProgressIndicator(progress = { 1f }, waveSpeed = 0.dp)
        LinearWavyProgressIndicator(progress = { 0.6f }, amplitude = { 0.5f }, wavelength = 25.dp, waveSpeed = 0.dp)
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            CircularProgressIndicator(progress = { 0f })
            CircularProgressIndicator(progress = { 0.05f })
            CircularProgressIndicator(progress = { 0.4f })
            CircularProgressIndicator(progress = { 0.97f })
            CircularProgressIndicator(progress = { 1f })
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            CircularWavyProgressIndicator(progress = { 0f }, waveSpeed = 0.dp)
            CircularWavyProgressIndicator(progress = { 0.05f }, waveSpeed = 0.dp)
            CircularWavyProgressIndicator(progress = { 0.4f }, waveSpeed = 0.dp)
            CircularWavyProgressIndicator(progress = { 0.8f }, waveSpeed = 0.dp)
            CircularWavyProgressIndicator(progress = { 1f }, waveSpeed = 0.dp)
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            LoadingIndicator(progress = { 0f })
            LoadingIndicator(progress = { 0.3f })
            LoadingIndicator(progress = { 0.6f })
            LoadingIndicator(progress = { 1f })
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            ContainedLoadingIndicator(progress = { 0f })
            ContainedLoadingIndicator(progress = { 0.3f })
            ContainedLoadingIndicator(progress = { 0.6f })
            ContainedLoadingIndicator(progress = { 1f })
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Circle.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Square.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Slanted.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Arch.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Fan.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Arrow.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.SemiCircle.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Oval.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Pill.toShape()))
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Triangle.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Diamond.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.ClamShell.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Pentagon.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Gem.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Sunny.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.VerySunny.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Cookie4Sided.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Cookie6Sided.toShape()))
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Cookie7Sided.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Cookie9Sided.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Cookie12Sided.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Ghostish.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Clover4Leaf.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Clover8Leaf.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Burst.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.SoftBurst.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Boom.toShape()))
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.SoftBoom.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Flower.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Puffy.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.PuffyDiamond.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.PixelCircle.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.PixelTriangle.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Bun.toShape()))
            Box(Modifier.size(36.dp).background(MaterialTheme.colorScheme.primary, MaterialShapes.Heart.toShape()))
        }
    }
}

/** Split buttons and the floating button menu. */
@OptIn(ExperimentalMaterial3Api::class, ExperimentalMaterial3ExpressiveApi::class)
@Composable
fun ActionsScreen() = MaterialTheme {
    Column(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.surface).padding(8.dp, 100.dp, 8.dp, 40.dp), Arrangement.spacedBy(6.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            SplitButtonLayout(leadingButton = { SplitButtonDefaults.LeadingButton(onClick = {}, enabled = true) { Text("Ab") } }, trailingButton = { SplitButtonDefaults.TrailingButton(checked = false, onCheckedChange = {}, enabled = true) { H(22.dp) } })
            SplitButtonLayout(leadingButton = { SplitButtonDefaults.LeadingButton(onClick = {}, enabled = true) { Text("Ab") } }, trailingButton = { SplitButtonDefaults.TrailingButton(checked = true, onCheckedChange = {}, enabled = true) { H(22.dp) } })
            SplitButtonLayout(leadingButton = { SplitButtonDefaults.LeadingButton(onClick = {}, enabled = false) { Text("Ab") } }, trailingButton = { SplitButtonDefaults.TrailingButton(checked = false, onCheckedChange = {}, enabled = false) { H(22.dp) } })
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            SplitButtonLayout(leadingButton = { SplitButtonDefaults.TonalLeadingButton(onClick = {}, enabled = true) { Text("Ab") } }, trailingButton = { SplitButtonDefaults.TonalTrailingButton(checked = false, onCheckedChange = {}, enabled = true) { H(22.dp) } })
            SplitButtonLayout(leadingButton = { SplitButtonDefaults.TonalLeadingButton(onClick = {}, enabled = true) { Text("Ab") } }, trailingButton = { SplitButtonDefaults.TonalTrailingButton(checked = true, onCheckedChange = {}, enabled = true) { H(22.dp) } })
            SplitButtonLayout(leadingButton = { SplitButtonDefaults.TonalLeadingButton(onClick = {}, enabled = false) { Text("Ab") } }, trailingButton = { SplitButtonDefaults.TonalTrailingButton(checked = false, onCheckedChange = {}, enabled = false) { H(22.dp) } })
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            SplitButtonLayout(leadingButton = { SplitButtonDefaults.OutlinedLeadingButton(onClick = {}, enabled = true) { Text("Ab") } }, trailingButton = { SplitButtonDefaults.OutlinedTrailingButton(checked = false, onCheckedChange = {}, enabled = true) { H(22.dp) } })
            SplitButtonLayout(leadingButton = { SplitButtonDefaults.OutlinedLeadingButton(onClick = {}, enabled = true) { Text("Ab") } }, trailingButton = { SplitButtonDefaults.OutlinedTrailingButton(checked = true, onCheckedChange = {}, enabled = true) { H(22.dp) } })
            SplitButtonLayout(leadingButton = { SplitButtonDefaults.OutlinedLeadingButton(onClick = {}, enabled = false) { Text("Ab") } }, trailingButton = { SplitButtonDefaults.OutlinedTrailingButton(checked = false, onCheckedChange = {}, enabled = false) { H(22.dp) } })
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            SplitButtonLayout(leadingButton = { SplitButtonDefaults.ElevatedLeadingButton(onClick = {}, enabled = true) { Text("Ab") } }, trailingButton = { SplitButtonDefaults.ElevatedTrailingButton(checked = false, onCheckedChange = {}, enabled = true) { H(22.dp) } })
            SplitButtonLayout(leadingButton = { SplitButtonDefaults.ElevatedLeadingButton(onClick = {}, enabled = true) { Text("Ab") } }, trailingButton = { SplitButtonDefaults.ElevatedTrailingButton(checked = true, onCheckedChange = {}, enabled = true) { H(22.dp) } })
            SplitButtonLayout(leadingButton = { SplitButtonDefaults.ElevatedLeadingButton(onClick = {}, enabled = false) { Text("Ab") } }, trailingButton = { SplitButtonDefaults.ElevatedTrailingButton(checked = false, onCheckedChange = {}, enabled = false) { H(22.dp) } })
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            SplitButtonLayout(leadingButton = { SplitButtonDefaults.LeadingButton(onClick = {}, modifier = Modifier.heightIn(min = 32.dp), shapes = SplitButtonDefaults.leadingButtonShapesFor(SplitButtonDefaults.ExtraSmallContainerHeight), contentPadding = SplitButtonDefaults.leadingButtonContentPaddingFor(SplitButtonDefaults.ExtraSmallContainerHeight)) { Text("A") } }, trailingButton = { SplitButtonDefaults.TrailingButton(onClick = {}, modifier = Modifier.heightIn(min = 32.dp), shapes = SplitButtonDefaults.trailingButtonShapesFor(SplitButtonDefaults.ExtraSmallContainerHeight), contentPadding = SplitButtonDefaults.trailingButtonContentPaddingFor(SplitButtonDefaults.ExtraSmallContainerHeight)) { H(SplitButtonDefaults.trailingButtonIconSizeFor(SplitButtonDefaults.ExtraSmallContainerHeight)) } })
            SplitButtonLayout(leadingButton = { SplitButtonDefaults.LeadingButton(onClick = {}, modifier = Modifier.heightIn(min = 56.dp), shapes = SplitButtonDefaults.leadingButtonShapesFor(SplitButtonDefaults.MediumContainerHeight), contentPadding = SplitButtonDefaults.leadingButtonContentPaddingFor(SplitButtonDefaults.MediumContainerHeight)) { Text("A") } }, trailingButton = { SplitButtonDefaults.TrailingButton(onClick = {}, modifier = Modifier.heightIn(min = 56.dp), shapes = SplitButtonDefaults.trailingButtonShapesFor(SplitButtonDefaults.MediumContainerHeight), contentPadding = SplitButtonDefaults.trailingButtonContentPaddingFor(SplitButtonDefaults.MediumContainerHeight)) { H(SplitButtonDefaults.trailingButtonIconSizeFor(SplitButtonDefaults.MediumContainerHeight)) } })
            SplitButtonLayout(leadingButton = { SplitButtonDefaults.LeadingButton(onClick = {}, modifier = Modifier.heightIn(min = 96.dp), shapes = SplitButtonDefaults.leadingButtonShapesFor(SplitButtonDefaults.LargeContainerHeight), contentPadding = SplitButtonDefaults.leadingButtonContentPaddingFor(SplitButtonDefaults.LargeContainerHeight)) { Text("A") } }, trailingButton = { SplitButtonDefaults.TrailingButton(onClick = {}, modifier = Modifier.heightIn(min = 96.dp), shapes = SplitButtonDefaults.trailingButtonShapesFor(SplitButtonDefaults.LargeContainerHeight), contentPadding = SplitButtonDefaults.trailingButtonContentPaddingFor(SplitButtonDefaults.LargeContainerHeight)) { H(SplitButtonDefaults.trailingButtonIconSizeFor(SplitButtonDefaults.LargeContainerHeight)) } })
        }
        Row(Modifier.weight(1f), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            FloatingActionButtonMenu(expanded = true, button = { ToggleFloatingActionButton(checked = true, onCheckedChange = {}) { with(ToggleFloatingActionButtonDefaults) { Box(Modifier.animateIcon({ checkedProgress })) { H(24.dp) } } } }) {
        FloatingActionButtonMenuItem(onClick = {}, text = { Text("Reply") }, icon = { H(24.dp) })
        FloatingActionButtonMenuItem(onClick = {}, text = { Text("Reply to all") }, icon = { H(24.dp) })
    }
            FloatingActionButtonMenu(expanded = false, button = { ToggleFloatingActionButton(checked = false, onCheckedChange = {}) { with(ToggleFloatingActionButtonDefaults) { Box(Modifier.animateIcon({ checkedProgress })) { H(24.dp) } } } }) {
        FloatingActionButtonMenuItem(onClick = {}, text = { Text("Reply") }, icon = { H(24.dp) })
        FloatingActionButtonMenuItem(onClick = {}, text = { Text("Reply to all") }, icon = { H(24.dp) })
    }
        }
    }
}

/** Floating toolbars, open and closed. */
@OptIn(ExperimentalMaterial3Api::class, ExperimentalMaterial3ExpressiveApi::class)
@Composable
fun ToolbarsScreen() = MaterialTheme {
    Column(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.surface).padding(8.dp, 60.dp, 8.dp, 20.dp), Arrangement.spacedBy(4.dp)) {
        HorizontalFloatingToolbar(expanded = true, colors = FloatingToolbarDefaults.standardFloatingToolbarColors(), leadingContent = { IconButton(onClick = {}) { H(24.dp) } }, trailingContent = { IconButton(onClick = {}) { H(24.dp) } }) { FilledIconButton(onClick = {}, modifier = Modifier.width(64.dp)) { H(24.dp) } }
        HorizontalFloatingToolbar(expanded = true, floatingActionButton = { FloatingToolbarDefaults.StandardFloatingActionButton(onClick = {}) { H(24.dp) } }, colors = FloatingToolbarDefaults.standardFloatingToolbarColors()) { IconButton(onClick = {}) { H(24.dp) }; IconButton(onClick = {}) { H(24.dp) } }
        HorizontalFloatingToolbar(expanded = false, colors = FloatingToolbarDefaults.standardFloatingToolbarColors(), leadingContent = { IconButton(onClick = {}) { H(24.dp) } }, trailingContent = { IconButton(onClick = {}) { H(24.dp) } }) { FilledIconButton(onClick = {}, modifier = Modifier.width(64.dp)) { H(24.dp) } }
        HorizontalFloatingToolbar(expanded = false, floatingActionButton = { FloatingToolbarDefaults.StandardFloatingActionButton(onClick = {}) { H(24.dp) } }, colors = FloatingToolbarDefaults.standardFloatingToolbarColors()) { IconButton(onClick = {}) { H(24.dp) }; IconButton(onClick = {}) { H(24.dp) } }
        HorizontalFloatingToolbar(expanded = true, colors = FloatingToolbarDefaults.vibrantFloatingToolbarColors(), leadingContent = { IconButton(onClick = {}) { H(24.dp) } }, trailingContent = { IconButton(onClick = {}) { H(24.dp) } }) { FilledIconButton(onClick = {}, modifier = Modifier.width(64.dp)) { H(24.dp) } }
        HorizontalFloatingToolbar(expanded = true, floatingActionButton = { FloatingToolbarDefaults.VibrantFloatingActionButton(onClick = {}) { H(24.dp) } }, colors = FloatingToolbarDefaults.vibrantFloatingToolbarColors()) { IconButton(onClick = {}) { H(24.dp) }; IconButton(onClick = {}) { H(24.dp) } }
        HorizontalFloatingToolbar(expanded = false, colors = FloatingToolbarDefaults.vibrantFloatingToolbarColors(), leadingContent = { IconButton(onClick = {}) { H(24.dp) } }, trailingContent = { IconButton(onClick = {}) { H(24.dp) } }) { FilledIconButton(onClick = {}, modifier = Modifier.width(64.dp)) { H(24.dp) } }
        HorizontalFloatingToolbar(expanded = false, floatingActionButton = { FloatingToolbarDefaults.VibrantFloatingActionButton(onClick = {}) { H(24.dp) } }, colors = FloatingToolbarDefaults.vibrantFloatingToolbarColors()) { IconButton(onClick = {}) { H(24.dp) }; IconButton(onClick = {}) { H(24.dp) } }
    }
}

/** Material 3 Expressive's menus, drawn in place. */
@OptIn(ExperimentalMaterial3Api::class, ExperimentalMaterial3ExpressiveApi::class)
@Composable
fun MenusScreen() = MaterialTheme {
    Column(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.surface).padding(8.dp, 60.dp, 8.dp, 20.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
          Column(Modifier.width(IntrinsicSize.Max), Arrangement.spacedBy(2.dp)) {
            DropdownMenuGroup(shapes = MenuDefaults.groupShape(0, 3), containerColor = MenuDefaults.groupStandardContainerColor) {
              MenuDefaults.DropdownMenuGroupLabel { Text("Show") }
              CheckableDropdownMenuItem(checked = true, onCheckedChange = {}, text = { Text("Check") }, shapes = MenuDefaults.itemShape(0, 3), leadingIcon = null, checkedLeadingIcon = { H(20.dp) }, enabled = true, colors = MenuDefaults.selectableItemColors())
              CheckableDropdownMenuItem(checked = false, onCheckedChange = {}, text = { Text("Check") }, shapes = MenuDefaults.itemShape(1, 3), leadingIcon = { H(20.dp) }, checkedLeadingIcon = { H(20.dp) }, enabled = true, colors = MenuDefaults.selectableItemColors())
              CheckableDropdownMenuItem(checked = true, onCheckedChange = {}, text = { Text("Check") }, shapes = MenuDefaults.itemShape(2, 3), leadingIcon = { H(20.dp) }, checkedLeadingIcon = { H(20.dp) }, enabled = false, colors = MenuDefaults.selectableItemColors())
            }
            DropdownMenuGroup(shapes = MenuDefaults.groupShape(1, 3), containerColor = MenuDefaults.groupStandardContainerColor) {
              SelectableDropdownMenuItem(selected = false, onClick = {}, text = { Text("Choice") }, shapes = MenuDefaults.itemShape(0, 3), trailingContent = { H(20.dp) }, colors = MenuDefaults.selectableItemColors())
              SelectableDropdownMenuItem(selected = true, onClick = {}, text = { Text("Choice") }, shapes = MenuDefaults.itemShape(1, 3), trailingContent = { H(20.dp) }, colors = MenuDefaults.selectableItemColors())
              SelectableDropdownMenuItem(selected = false, onClick = {}, text = { Text("Choice") }, shapes = MenuDefaults.itemShape(2, 3), trailingContent = { H(20.dp) }, colors = MenuDefaults.selectableItemColors())
            }
            DropdownMenuGroup(shapes = MenuDefaults.groupShape(2, 3), containerColor = MenuDefaults.groupStandardContainerColor) {
              DropdownMenuItem(onClick = {}, text = { Text("Print") }, shape = MenuDefaults.leadingItemShape, leadingIcon = { H(20.dp) }, trailingContent = { MenuDefaults.DropdownMenuItemTrailingLabel { Text("Ctrl P") } }, colors = MenuDefaults.itemColors())
              DropdownMenuItem(onClick = {}, text = { Text("Close") }, shape = MenuDefaults.trailingItemShape, supportingText = { Text("Changes are kept") }, colors = MenuDefaults.itemColors())
            }
          }
          Column(Modifier.width(IntrinsicSize.Max), Arrangement.spacedBy(2.dp)) {
            DropdownMenuGroup(shapes = MenuDefaults.groupShape(0, 3), containerColor = MenuDefaults.groupVibrantContainerColor) {
              MenuDefaults.DropdownMenuGroupLabel { Text("Show") }
              CheckableDropdownMenuItem(checked = true, onCheckedChange = {}, text = { Text("Check") }, shapes = MenuDefaults.itemShape(0, 3), leadingIcon = null, checkedLeadingIcon = { H(20.dp) }, enabled = true, colors = MenuDefaults.selectableItemVibrantColors())
              CheckableDropdownMenuItem(checked = false, onCheckedChange = {}, text = { Text("Check") }, shapes = MenuDefaults.itemShape(1, 3), leadingIcon = { H(20.dp) }, checkedLeadingIcon = { H(20.dp) }, enabled = true, colors = MenuDefaults.selectableItemVibrantColors())
              CheckableDropdownMenuItem(checked = true, onCheckedChange = {}, text = { Text("Check") }, shapes = MenuDefaults.itemShape(2, 3), leadingIcon = { H(20.dp) }, checkedLeadingIcon = { H(20.dp) }, enabled = false, colors = MenuDefaults.selectableItemVibrantColors())
            }
            DropdownMenuGroup(shapes = MenuDefaults.groupShape(1, 3), containerColor = MenuDefaults.groupVibrantContainerColor) {
              SelectableDropdownMenuItem(selected = false, onClick = {}, text = { Text("Choice") }, shapes = MenuDefaults.itemShape(0, 3), trailingContent = { H(20.dp) }, colors = MenuDefaults.selectableItemVibrantColors())
              SelectableDropdownMenuItem(selected = true, onClick = {}, text = { Text("Choice") }, shapes = MenuDefaults.itemShape(1, 3), trailingContent = { H(20.dp) }, colors = MenuDefaults.selectableItemVibrantColors())
              SelectableDropdownMenuItem(selected = false, onClick = {}, text = { Text("Choice") }, shapes = MenuDefaults.itemShape(2, 3), trailingContent = { H(20.dp) }, colors = MenuDefaults.selectableItemVibrantColors())
            }
            DropdownMenuGroup(shapes = MenuDefaults.groupShape(2, 3), containerColor = MenuDefaults.groupVibrantContainerColor) {
              DropdownMenuItem(onClick = {}, text = { Text("Print") }, shape = MenuDefaults.leadingItemShape, leadingIcon = { H(20.dp) }, trailingContent = { MenuDefaults.DropdownMenuItemTrailingLabel { Text("Ctrl P") } }, colors = MenuDefaults.itemVibrantColors())
              DropdownMenuItem(onClick = {}, text = { Text("Close") }, shape = MenuDefaults.trailingItemShape, supportingText = { Text("Changes are kept") }, colors = MenuDefaults.itemVibrantColors())
            }
          }
        }
    }
}

/** Range, centred and upright sliders. */
@OptIn(ExperimentalMaterial3Api::class, ExperimentalMaterial3ExpressiveApi::class)
@Composable
fun SlidersScreen() = MaterialTheme {
    Column(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.surface).padding(16.dp, 60.dp, 16.dp, 20.dp), Arrangement.spacedBy(8.dp)) {
        RangeSlider(rememberRangeSliderState(0.2f, 0.7f), {})
        RangeSlider(rememberRangeSliderState(0f, 1f), {})
        RangeSlider(rememberRangeSliderState(20f, 60f, 4, 0f..100f), {})
        RangeSlider(rememberRangeSliderState(0.4f, 0.45f), {}, enabled = false)
        for ((v, n) in listOf(0.2f to 0, 0.5f to 0, 0.8f to 0, 0.3f to 9)) {
            val state = rememberSliderState(v, n)
            Slider(state, {}, track = { SliderDefaults.CenteredTrack(it) })
        }
        val thick = rememberSliderState(0.02f)
        Slider(thick, {}, track = { SliderDefaults.Track(it, trackCornerSize = 4.dp) })
        Row(Modifier.height(240.dp), Arrangement.spacedBy(24.dp)) {
            VerticalSlider(rememberSliderState(0.3f), {})
            VerticalSlider(rememberSliderState(0.3f), {}, topToBottom = false)
            VerticalSlider(rememberSliderState(0.6f, 4), {})
            VerticalSlider(rememberSliderState(0.3f), {}, enabled = false)
            VerticalSlider(rememberSliderState(0.7f), {}, track = { SliderDefaults.CenteredTrack(it) })
        }
    }
}
