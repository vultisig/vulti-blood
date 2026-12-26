// Material 3 in Vulti Blood's red palette (errors magenta): the same roles and colours as Android
// (android/vault/src/main/java/com/vulti/app/ui/Theme.kt) and the Apple apps.
// Light or dark follows the system's setting (SystemTheme), not Compose's
// isSystemInDarkTheme, which on Windows and Linux does not read it.
package com.vulti.desktop.ui

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.staticCompositionLocalOf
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
    primary = Color(0xFFFF4A55),
    onPrimary = Color(0xFF26000A),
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
    surfaceTint = Color(0xFFFF4A55),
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

/** Whether the app is drawn dark (from the system's setting, or a screenshot's choice). */
private val LocalDark = staticCompositionLocalOf { false }

/** Whether the app is drawn dark: the help pages' screenshots match it. */
val appDark: Boolean
    @Composable @ReadOnlyComposable get() = LocalDark.current

/**
 * Desktop sizes: Material's phone type scale is a little large next to a
 * mouse pointer and a 96 dpi screen, so the body and title sizes step down one notch.
 */
private val DesktopType: Typography = Typography().let { t ->
    t.copy(
        headlineLarge = t.headlineMedium,
        headlineSmall = t.headlineSmall.copy(fontSize = t.headlineSmall.fontSize * 0.92f),
        titleLarge = t.titleLarge.copy(fontSize = t.titleLarge.fontSize * 0.95f),
        bodyLarge = t.bodyLarge.copy(fontSize = t.bodyLarge.fontSize * 0.94f),
    )
}

@Composable
fun VultiTheme(dark: Boolean, content: @Composable () -> Unit) {
    CompositionLocalProvider(LocalDark provides dark) {
        MaterialTheme(colorScheme = if (dark) Dark else Light, typography = DesktopType, content = content)
    }
}

/** The link dot: green when linked (the same meaning on every platform). */
val linkedGreen: Color
    @Composable @ReadOnlyComposable get() = if (LocalDark.current) Color(0xFF6DD58C) else Color(0xFF1E8E3E)

/** Pending saves, warnings, the "decoy" pill: the amber "needs a look" colour (orange on Apple). */
val reviewAmber: Color
    @Composable @ReadOnlyComposable get() = if (LocalDark.current) Color(0xFFFFB951) else Color(0xFF9A5B00)
