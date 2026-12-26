package com.agentcode.app.ui

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

/**
 * Dark-only theme: deep navy surfaces with violet and cyan accents,
 * in the spirit of modern AI coding tools.
 */
private val DarkColors = darkColorScheme(
    primary = Color(0xFF8B7CF8),
    onPrimary = Color(0xFF0B1120),
    primaryContainer = Color(0xFF2A2350),
    onPrimaryContainer = Color(0xFFD6CCFF),
    secondary = Color(0xFF22D3EE),
    onSecondary = Color(0xFF06202A),
    secondaryContainer = Color(0xFF0E3A44),
    onSecondaryContainer = Color(0xFFA5F3FC),
    tertiary = Color(0xFFF59E0B),
    onTertiary = Color(0xFF231503),
    tertiaryContainer = Color(0xFF4A2E0B),
    onTertiaryContainer = Color(0xFFFFD79A),
    background = Color(0xFF0B1120),
    onBackground = Color(0xFFE6EDF7),
    surface = Color(0xFF0F172A),
    onSurface = Color(0xFFE6EDF7),
    surfaceVariant = Color(0xFF1E293B),
    onSurfaceVariant = Color(0xFFA9B4C6),
    outline = Color(0xFF334155),
    outlineVariant = Color(0xFF233046),
    error = Color(0xFFFF6B6B),
    onError = Color(0xFF2B0D0D),
    errorContainer = Color(0xFF3A1520),
    onErrorContainer = Color(0xFFFFD5D5),
    scrim = Color(0xFF000000),
    inverseSurface = Color(0xFFE6EDF7),
    inverseOnSurface = Color(0xFF0F172A)
)

@Composable
fun AgentCodeTheme(content: @Composable () -> Unit) {
    // The app is dark-only by design; isSystemInDarkTheme() is intentionally ignored.
    isSystemInDarkTheme()
    MaterialTheme(
        colorScheme = DarkColors,
        content = content
    )
}
