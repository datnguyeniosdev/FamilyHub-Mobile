package vn.familyhug.nativeapp.features.shell

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Construction
import androidx.compose.material3.Icon
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import vn.familyhug.nativeapp.core.Loc
import vn.familyhug.nativeapp.ui.Announcer
import vn.familyhug.nativeapp.ui.LocalPalette
import vn.familyhug.nativeapp.ui.LocalUiStyle
import vn.familyhug.nativeapp.ui.SfIcons
import vn.familyhug.nativeapp.ui.UiStyle
import vn.familyhug.nativeapp.ui.UiStyleController

/**
 * Honest placeholder for a screen that has not been ported from the iOS app yet. It never fakes content.
 */
@Composable
fun PendingPortScreen(name: String) {
    val p = LocalPalette.current
    val style = LocalUiStyle.current
    Surface(Modifier.fillMaxSize(), color = p.page) {
        Column(
            Modifier.fillMaxSize().padding(24.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center,
        ) {
            Icon(
                Icons.Outlined.Construction,
                contentDescription = null,
                tint = p.inkSecondary,
                modifier = Modifier.size(48.dp),
            )
            Spacer(Modifier.height(16.dp))
            Text("Chưa port", fontSize = style.sizes.title.sp, fontWeight = FontWeight.Bold, color = p.ink)
            Spacer(Modifier.height(8.dp))
            Text(
                "$name — màn hình này sẽ được port từ ứng dụng iOS trong worktree này.",
                fontSize = style.sizes.body.sp,
                color = p.inkSecondary,
                textAlign = TextAlign.Center,
            )
        }
    }
}

private val UiStyle.modeIcon: String
    get() = when (this) {
        UiStyle.Standard -> "person"
        UiStyle.Senior -> "eye"
        UiStyle.Kids -> "face.smiling"
    }
private val UiStyle.modeDescKey: String
    get() = when (this) {
        UiStyle.Standard -> "all_features_navigation_bar"
        UiStyle.Senior -> "very_large_text_one"
        UiStyle.Kids -> "bright_colors_big_buttons"
    }

/** Interface style picker (iOS `ModeSettingsView`): Standard / Senior / Kids. Presentation only — never permissions. */
@Composable
fun ModeSettingsScreen() {
    val p = LocalPalette.current
    val style = LocalUiStyle.current
    val view = LocalView.current
    val announcer = remember { Announcer(view) }
    Surface(Modifier.fillMaxSize(), color = p.page) {
        Column(
            Modifier.fillMaxSize().statusBarsPadding().padding(24.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Text(
                Loc.tr("interface_style"),
                fontSize = style.sizes.title.sp,
                fontWeight = FontWeight.Bold,
                color = p.ink,
            )
            UiStyle.entries.forEach { m ->
                val selected = style == m
                val label = Loc.tr(if (m == UiStyle.Standard) "standard" else if (m == UiStyle.Senior) "senior" else "kids")
                Surface(
                    shape = androidx.compose.foundation.shape.RoundedCornerShape(20.dp),
                    color = if (selected) p.sage else p.surface,
                    border = androidx.compose.foundation.BorderStroke(
                        1.dp,
                        if (selected) p.primary else p.border,
                    ),
                    modifier = Modifier
                        .fillMaxWidth()
                        .clickable {
                            UiStyleController.style = m
                            announcer.announce(Loc.tr("a11y_value_style_selected", label))
                        },
                ) {
                    Row(Modifier.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                        Icon(
                            SfIcons.map(m.modeIcon),
                            contentDescription = null,
                            tint = if (selected) p.primary else p.inkSecondary,
                            modifier = Modifier.size(28.dp),
                        )
                        Spacer(Modifier.width(16.dp))
                        Column {
                            Text(
                                label,
                                fontSize = style.sizes.body.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = p.ink,
                            )
                            Text(
                                Loc.tr(m.modeDescKey),
                                fontSize = style.sizes.supporting.sp,
                                color = p.inkSecondary,
                            )
                        }
                    }
                }
            }
        }
    }
}
