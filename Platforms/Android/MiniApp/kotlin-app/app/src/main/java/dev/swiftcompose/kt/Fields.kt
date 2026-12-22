package dev.swiftcompose.kt

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.text.BasicSecureTextField
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.text.input.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** Text fields of every kind the typing test uses. Fields.swift is the same screen in Swift. */
@Composable
fun Fields() {
    val name = rememberTextFieldState("Hello brave new world"); val notes = rememberTextFieldState("Line one\nA longer second line that wraps around at the edge of the field 👋 done, isn't it?\n\nLast")
    val number = rememberTextFieldState(""); val secret = rememberTextFieldState("secret")
    val style = TextStyle(fontSize = 18.sp, color = ink)
    fun box(hint: String, s: TextFieldState) = TextFieldDecorator { inner ->
        Box(Modifier.fillMaxWidth().border(1.dp, Color(0xFF79747E)).padding(12.dp)) {
            if (s.text.isEmpty()) BasicText(hint, style = TextStyle(fontSize = 18.sp, color = Color(0xFF79747E)))
            inner()
        }
    }
    Column(Modifier.fillMaxSize().background(Color.White).padding(16.dp), Arrangement.spacedBy(16.dp)) {
        BasicTextField(name, Modifier.fillMaxWidth(), textStyle = style, keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Words, imeAction = ImeAction.Next),
            lineLimits = TextFieldLineLimits.SingleLine, decorator = box("Name", name))
        BasicTextField(notes, Modifier.fillMaxWidth(), textStyle = style, decorator = box("Notes", notes))
        BasicTextField(number, Modifier.fillMaxWidth(), inputTransformation = InputTransformation.maxLength(6), textStyle = style,
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number, imeAction = ImeAction.Done), lineLimits = TextFieldLineLimits.SingleLine, decorator = box("Number", number))
        BasicSecureTextField(secret, Modifier.fillMaxWidth(), textStyle = style, decorator = box("Password", secret))
    }
}
