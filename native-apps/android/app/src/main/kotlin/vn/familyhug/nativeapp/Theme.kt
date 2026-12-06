package vn.familyhug.nativeapp

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

/** Tokens ported from docs/design-tokens.json. */
object Brand {
    val Primary = Color(0xFF005B55)
    val PrimaryDeep = Color(0xFF003D36)
    val Success = Color(0xFF28764F)
    val Emergency = Color(0xFFC92D2D)
    val Sage = Color(0xFFDCECE0)
    val Page = Color(0xFFF4F8F2)
    val Ink = Color(0xFF202B28)
    val InkSecondary = Color(0xFF52665D)
}

@Composable
fun FamilyHugTheme(content: @Composable () -> Unit) = MaterialTheme(
    colorScheme = lightColorScheme(primary = Brand.Primary, background = Brand.Page, surface = Brand.Page, onSurface = Brand.Ink),
    content = content,
)
