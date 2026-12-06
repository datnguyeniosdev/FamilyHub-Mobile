package vn.familyhug.nativeapp.ui

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.ColorScheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp

/**
 * Design tokens ported from `docs/design-tokens.json` — the generated source of truth — for the Standard,
 * Senior and Kids modes in light and dark. Sizes are sp/dp, so system text scaling always applies
 * (spec §5: no global clamp, no FittedBox on critical labels).
 */
object Brand {
    val PrimaryDeep = Color(0xFF003D36)
    val Warning = Color(0xFFF6C85F)
    /** Hero face colours for the inactive check-in states; the same on every screen (iOS `HeroCheckInButton`). */
    val Muted = Color(0xFF6B7C74) // expired / not due
    val Retry = Color(0xFF8A5A00) // queued / failed
}

/** One palette per mode × light/dark, from the mode tables in design-tokens.json. */
data class Palette(
    val primary: Color,
    val onPrimary: Color,
    val success: Color,
    val emergency: Color,
    val page: Color,
    val surface: Color,
    val sage: Color,
    val ink: Color,
    val inkSecondary: Color,
    val border: Color,
    val danger: Color,
)

data class SizeTokens(
    val display: Int,
    val title: Int,
    val body: Int,
    val supporting: Int,
    val buttonFont: Int,
    val primaryHeight: Int,
    val rowHeight: Int,
    val actionBarHeight: Int,
    val chipHeight: Int,
    val checkInDiameter: Int,
    val cardRadius: Int,
    val buttonRadius: Int,
)

/** Presentation style. Never changes permissions and never changes structure (rules R3). */
enum class UiStyle(val sizes: SizeTokens, val minTouchDp: Int) {
    Standard(SizeTokens(32, 24, 17, 15, 18, 60, 64, 72, 30, 264, 20, 28), 48),
    Senior(SizeTokens(40, 30, 22, 18, 22, 76, 88, 88, 36, 288, 20, 32), 64),
    Kids(SizeTokens(34, 26, 19, 16, 20, 64, 72, 80, 34, 264, 24, 32), 48),
}

/**
 * Demo stand-in for the ported `SettingsStore`: which style the app renders. Real persistence arrives with
 * the Settings port; the value lives above the layout so window changes never recreate it (spec §3).
 */
object UiStyleController {
    var style by mutableStateOf(UiStyle.Standard)
}

private fun palette(style: UiStyle, dark: Boolean): Palette = when (style) {
    UiStyle.Standard -> if (dark) Palette(
        Color(0xFF91D5C5), Color(0xFF00201D), Color(0xFF7FD1A0), Color(0xFFFFB4AB),
        Color(0xFF101C19), Color(0xFF1A2924), Color(0xFF294138),
        Color(0xFFF1F6F2), Color(0xFFB5C9BE), Color(0xFF40584D), Color(0xFFFFB4AB),
    ) else Palette(
        Color(0xFF005B55), Color(0xFFFFFFFF), Color(0xFF28764F), Color(0xFFC92D2D),
        Color(0xFFF0F3EB), Color(0xFFF8F8F6), Color(0xFFDCECE0),
        Color(0xFF202B28), Color(0xFF52665D), Color(0xFFDCE5DF), Color(0xFF9B1F1F),
    )
    UiStyle.Senior -> if (dark) Palette(
        Color(0xFF91D5C5), Color(0xFF00201D), Color(0xFF7FD1A0), Color(0xFFFFB4AB),
        Color(0xFF0A1512), Color(0xFF14211D), Color(0xFF294138),
        Color(0xFFFFFFFF), Color(0xFFD0DED7), Color(0xFF6A8478), Color(0xFFFFB4AB),
    ) else Palette(
        Color(0xFF005B55), Color(0xFFFFFFFF), Color(0xFF28764F), Color(0xFFC92D2D),
        Color(0xFFFAFCF8), Color(0xFFFFFFFF), Color(0xFFDCECE0),
        Color(0xFF1A1612), Color(0xFF37463F), Color(0xFFA9BAAE), Color(0xFF9B1F1F),
    )
    UiStyle.Kids -> if (dark) Palette(
        Color(0xFF91D5C5), Color(0xFF00201D), Color(0xFF7FD1A0), Color(0xFFFFB4AB),
        Color(0xFF101C19), Color(0xFF1A2924), Color(0xFF294138),
        Color(0xFFF1F6F2), Color(0xFFB5C9BE), Color(0xFF40584D), Color(0xFFFFB4AB),
    ) else Palette(
        Color(0xFF005B55), Color(0xFFFFFFFF), Color(0xFF28764F), Color(0xFFC92D2D),
        Color(0xFFFFF7E6), Color(0xFFFFFDF9), Color(0xFFDCECE0),
        Color(0xFF2F2A24), Color(0xFF574F40), Color(0xFFEBD9B4), Color(0xFF9B1F1F),
    )
}

private fun UiStyle.typography(): Typography {
    val s = sizes
    return Typography(
        displayLarge = TextStyle(fontSize = s.display.sp, fontWeight = FontWeight.Bold),
        titleLarge = TextStyle(fontSize = s.title.sp, fontWeight = FontWeight.Bold),
        titleMedium = TextStyle(fontSize = s.title.sp, fontWeight = FontWeight.SemiBold),
        bodyLarge = TextStyle(fontSize = s.body.sp),
        bodyMedium = TextStyle(fontSize = s.body.sp),
        bodySmall = TextStyle(fontSize = s.supporting.sp),
        labelLarge = TextStyle(fontSize = s.buttonFont.sp, fontWeight = FontWeight.SemiBold),
    )
}

private fun scheme(p: Palette, dark: Boolean): ColorScheme {
    val base = if (dark) darkColorScheme() else lightColorScheme()
    return base.copy(
        primary = p.primary,
        onPrimary = p.onPrimary,
        background = p.page,
        onBackground = p.ink,
        surface = p.surface,
        onSurface = p.ink,
        surfaceVariant = p.sage,
        onSurfaceVariant = p.inkSecondary,
        secondary = p.inkSecondary,
        onSecondary = p.page,
        outline = p.border,
        error = p.danger,
    )
}

val LocalUiStyle = staticCompositionLocalOf { UiStyle.Standard }
val LocalPalette = staticCompositionLocalOf { palette(UiStyle.Standard, dark = false) }

@Composable
fun FamilyHugTheme(
    style: UiStyle = UiStyleController.style,
    darkTheme: Boolean = isSystemInDarkTheme(),
    content: @Composable () -> Unit,
) {
    val p = palette(style, darkTheme)
    CompositionLocalProvider(LocalUiStyle provides style, LocalPalette provides p) {
        MaterialTheme(colorScheme = scheme(p, darkTheme), typography = style.typography(), content = content)
    }
}
