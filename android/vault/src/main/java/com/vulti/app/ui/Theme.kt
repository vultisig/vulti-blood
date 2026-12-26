// Material 3 in Vulti's own palette, Vulti Blood's red, the same on every Android phone and the
// same roles as on the Mac and iPhone (apple/Shared/UI/Palette.swift). Taken
// from the warm amber scheme Android derived for the owner's Pixel (seed
// #F0C180, tonal spot), then moved to red; errors are magenta.
package com.vulti.app.ui

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.ui.graphics.Color

private val Light = lightColorScheme(
    primary = Color(0xFFB3122A),
    onPrimary = Color(0xFFFFF7F7),
    primaryContainer = Color(0xFFFFB3B3),
    onPrimaryContainer = Color(0xFF5F0A17),
    inversePrimary = Color(0xFFFFB3B3),
    secondary = Color(0xFF6A474A),
    onSecondary = Color(0xFFFFF7F7),
    secondaryContainer = Color(0xFFF2C4C8),
    onSecondaryContainer = Color(0xFF60363A),
    tertiary = Color(0xFF7C4448),
    onTertiary = Color(0xFFFEF6F7),
    tertiaryContainer = Color(0xFFEFA5AB),
    onTertiaryContainer = Color(0xFF5E2126),
    background = Color(0xFFFEF5F6),
    onBackground = Color(0xFF392628),
    surface = Color(0xFFFEF5F6),
    onSurface = Color(0xFF392628),
    surfaceVariant = Color(0xFFECD2D4),
    onSurfaceVariant = Color(0xFF665254),
    surfaceTint = Color(0xFFB3122A),
    inverseSurface = Color(0xFF120809),
    inverseOnSurface = Color(0xFFA29495),
    error = Color(0xFF8B1D8F),
    onError = Color(0xFFFFF7FF),
    errorContainer = Color(0xFFF3B2F7),
    onErrorContainer = Color(0xFF4E0051),
    outline = Color(0xFF826D6F),
    outlineVariant = Color(0xFFBAA3A5),
    scrim = Color(0xFF000000),
    surfaceBright = Color(0xFFFEF5F6),
    surfaceContainer = Color(0xFFF6E1E2),
    surfaceContainerHigh = Color(0xFFF1DADC),
    surfaceContainerHighest = Color(0xFFECD2D4),
    surfaceContainerLow = Color(0xFFFCE7E9),
    surfaceContainerLowest = Color(0xFFFFFFFF),
    surfaceDim = Color(0xFFE4CACC),
)

private val Dark = darkColorScheme(
    primary = Color(0xFFFF6B70),
    onPrimary = Color(0xFF3D0007),
    primaryContainer = Color(0xFF7A1020),
    onPrimaryContainer = Color(0xFFFFDAD9),
    inversePrimary = Color(0xFFA3172B),
    secondary = Color(0xFFD5A9AC),
    onSecondary = Color(0xFF4D2629),
    secondaryContainer = Color(0xFF482225),
    onSecondaryContainer = Color(0xFFCEA1A5),
    tertiary = Color(0xFFF5BBC0),
    onTertiary = Color(0xFF69292F),
    tertiaryContainer = Color(0xFFEFA5AB),
    onTertiaryContainer = Color(0xFF5E2126),
    background = Color(0xFF120809),
    onBackground = Color(0xFFEFD5D7),
    surface = Color(0xFF120809),
    onSurface = Color(0xFFEFD5D7),
    surfaceVariant = Color(0xFF2C1A1B),
    onSurfaceVariant = Color(0xFFB39C9E),
    surfaceTint = Color(0xFFFF6B70),
    inverseSurface = Color(0xFFFEF5F6),
    inverseOnSurface = Color(0xFF594E4F),
    error = Color(0xFFF0A0F5),
    onError = Color(0xFF3B003D),
    errorContainer = Color(0xFF6D1171),
    onErrorContainer = Color(0xFFF6C4F9),
    outline = Color(0xFF7D686A),
    outlineVariant = Color(0xFF503A3C),
    scrim = Color(0xFF000000),
    surfaceBright = Color(0xFF332022),
    surfaceContainer = Color(0xFF1E1112),
    surfaceContainerHigh = Color(0xFF251617),
    surfaceContainerHighest = Color(0xFF2C1A1B),
    surfaceContainerLow = Color(0xFF170C0D),
    surfaceContainerLowest = Color(0xFF000000),
    surfaceDim = Color(0xFF120809),
)

@Composable
fun VultiTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = if (isSystemInDarkTheme()) Dark else Light, content = content)
}

/** The link dot: green when linked (the same meaning on every platform). */
val linkedGreen: Color
    @Composable @ReadOnlyComposable get() = if (isSystemInDarkTheme()) Color(0xFF6DD58C) else Color(0xFF1E8E3E)

/** The "decoy" row label: slate blue (the same on Apple). */
val decoyRed: Color
    @Composable @ReadOnlyComposable get() = if (isSystemInDarkTheme()) Color(0xFFA8BCE8) else Color(0xFF4A5F8C)

/** Pending saves: the amber "needs a look" colour (orange on Apple). */
val reviewAmber: Color
    @Composable @ReadOnlyComposable get() = if (isSystemInDarkTheme()) Color(0xFFFFB951) else Color(0xFF9A5B00)
