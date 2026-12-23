package dev.swiftcompose.kt

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.unit.*

/** Things that cost much when they open: dialogs with pickers, sheets, menus, and months that scroll in. Opening.swift is the same in Swift. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun OpeningScreen() = MaterialTheme(lightColorScheme()) {
    var open by remember { mutableIntStateOf(0) }; val close = { open = 0 }
    Column(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.surface).safeDrawingPadding()) {
        Row { for ((i, n) in listOf("Date", "Time", "Sheet", "Menu", "Pics").withIndex()) Box {
            TextButton(onClick = { open = i + 1 }) { Text(n) }
            if (i == 3) DropdownMenu(open == 4, close) { for (k in 0 until 8) DropdownMenuItem(text = { Text("Choice $k") }, onClick = close) }
        } }
        if (open == 5) Column { for (k in 0 until 6) Image(androidx.compose.ui.res.painterResource(if (k % 2 == 0) R.drawable.photo else R.drawable.boat), null, Modifier.size(90.dp)) }
        else DateRangePicker(rememberDateRangePickerState(), Modifier.weight(1f))
    }
    if (open == 1) DatePickerDialog(close, { TextButton(close) { Text("OK") } }) { DatePicker(rememberDatePickerState()) }
    if (open == 2) TimePickerDialog(close, { TextButton(close) { Text("OK") } }, { Text("Time") }) { TimePicker(rememberTimePickerState(9, 30, false)) }
    if (open == 3) ModalBottomSheet(close) { LazyColumn { items(60) { ListItem(headlineContent = { Text("Row $it") }, supportingContent = { Text("Under it") }) } } }
}
