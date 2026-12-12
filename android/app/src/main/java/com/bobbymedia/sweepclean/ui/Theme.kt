package com.bobbymedia.sweepclean.ui

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import com.bobbymedia.sweepclean.core.Category

val Navy = Color(0xFF0F172A)
val Card = Color(0xFF1E293B)
val Sky = Color(0xFF38BDF8)
val Mint = Color(0xFF34D399)
val Amber = Color(0xFFFBBF24)
val Rose = Color(0xFFFB7185)
val Muted = Color(0xFF94A3B8)

private val scheme = darkColorScheme(
    primary = Sky,
    onPrimary = Navy,
    secondary = Mint,
    background = Navy,
    onBackground = Color.White,
    surface = Navy,
    onSurface = Color.White,
    surfaceVariant = Card,
    onSurfaceVariant = Muted,
    surfaceContainer = Card,
    surfaceContainerHigh = Card,
    error = Rose,
)

@Composable
fun SweepCleanTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = scheme, content = content)
}

fun categoryColor(c: Category): Color = when (c) {
    Category.VIDEOS -> Color(0xFFF472B6)
    Category.PHOTOS -> Color(0xFF38BDF8)
    Category.AUDIO -> Color(0xFFA78BFA)
    Category.APKS -> Color(0xFF34D399)
    Category.DOCUMENTS -> Color(0xFFFBBF24)
    Category.DOWNLOADS -> Color(0xFFFB923C)
    Category.OTHER -> Color(0xFF64748B)
}
