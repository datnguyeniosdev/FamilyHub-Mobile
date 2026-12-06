package vn.familyhug.nativeapp.features.home

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Check
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import vn.familyhug.nativeapp.a11y.HomeA11y
import vn.familyhug.nativeapp.core.CheckInRepository
import vn.familyhug.nativeapp.core.DemoData
import vn.familyhug.nativeapp.core.Loc
import vn.familyhug.nativeapp.core.timeHM
import vn.familyhug.nativeapp.features.checkin.CheckInViewModel
import vn.familyhug.nativeapp.features.checkin.CheckInContent
import vn.familyhug.nativeapp.features.checkin.HelpState
import vn.familyhug.nativeapp.features.checkin.HelpViewModel
import vn.familyhug.nativeapp.ui.Announcer
import vn.familyhug.nativeapp.ui.LocalPalette
import vn.familyhug.nativeapp.ui.LocalUiStyle
import vn.familyhug.nativeapp.ui.QuietAction
import vn.familyhug.nativeapp.ui.SfIcons
import vn.familyhug.nativeapp.ui.UiStyle

/**
 * E01 Member Home (Standard), E02 Senior, E03 Kids: ONE layout — greeting · the question · the check-in
 * button · Call | Help. Check-in, Call and Help finish in place in every style. Port of iOS `HomeView`.
 */
@Composable
fun HomeScreen(
    repo: CheckInRepository,
    onOpenModeSettings: () -> Unit,
    onOpenInbox: () -> Unit,
) {
    val p = LocalPalette.current
    val style = LocalUiStyle.current
    val context = LocalContext.current
    val model: CheckInViewModel = viewModel { CheckInViewModel("oc-demo", repo) }
    val help: HelpViewModel = viewModel { HelpViewModel(demo = true) } // demo stand-in, iOS `-fhDemo`
    val ui by model.ui.collectAsStateWithLifecycle()
    val helpState by help.state.collectAsStateWithLifecycle()
    LaunchedEffect(Unit) { model.load() }

    val view = LocalView.current
    val announcer = remember { Announcer(view) }
    var lastHelp by remember { mutableStateOf<HelpState?>(null) }
    LaunchedEffect(helpState) {
        val prev = lastHelp
        lastHelp = helpState
        if (prev != null && prev != helpState) announcer.announce(HomeA11y.helpAnnouncement(helpState))
    }

    Column(Modifier.fillMaxSize().background(p.page)) {
        Row(
            Modifier.fillMaxWidth().padding(start = 24.dp, end = 24.dp, top = 8.dp),
            verticalAlignment = Alignment.Top,
        ) {
            Column(
                Modifier.weight(1f).semantics(mergeDescendants = true) { heading() }, // greeting then name, read as one heading
            ) {
                Text(Loc.tr("good_morning"), fontSize = style.sizes.body.sp, color = p.inkSecondary)
                Text(
                    DemoData.displayName,
                    fontSize = style.sizes.display.sp,
                    fontWeight = FontWeight.Bold,
                    color = p.ink,
                )
            }
            HeaderActions(onOpenModeSettings = onOpenModeSettings, onOpenInbox = onOpenInbox)
        }

        // Short windows (landscape, open fold): the button gives way before anything is pushed off screen,
        // and the page scrolls if it still does not fit (large text).
        BoxWithConstraints(Modifier.fillMaxWidth().weight(1f)) {
            val compactWidth = maxWidth < 500.dp // narrow: the question wraps, the button sits in the free space
            val maxDiameter = maxOf(200.dp, maxHeight - style.sizes.primaryHeight.dp - (if (compactWidth) 380.dp else 330.dp))
            Column(
                Modifier.fillMaxSize().verticalScroll(rememberScrollState()),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                CheckInContent(
                    ui = ui,
                    compact = compactWidth,
                    maxDiameter = maxDiameter,
                    onConfirm = { model.confirm() },
                    onRetryLoad = { model.load() },
                )
            }
        }

        // Pinned Call/Help row. Both are in-place actions; the row never moves (rules R1).
        Row(
            Modifier
                .fillMaxWidth()
                .background(p.page)
                .padding(start = 24.dp, end = 24.dp, top = 8.dp, bottom = 16.dp),
            horizontalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            QuietAction(
                title = Loc.tr("call_value", DemoData.contactName),
                icon = SfIcons.map("phone"),
                tint = p.success,
                hint = Loc.tr("a11y_double_tap_to_start"),
                modifier = Modifier.weight(1f),
            ) {
                // The OS dialer, which is the system's job; we never claim the call connected.
                context.startActivity(Intent(Intent.ACTION_DIAL, Uri.parse("tel:${DemoData.contactPhone}")))
            }
            val hs = helpState
            val helpTitle = when (hs) {
                HelpState.Idle -> Loc.tr("need_help")
                HelpState.Sending -> Loc.tr("sending_progress")
                is HelpState.Sent ->
                    if (style == UiStyle.Kids) Loc.tr("reported") else Loc.tr("family_notified")
                HelpState.Failed -> Loc.tr("could_not_send")
            }
            val helpSub = when (hs) {
                is HelpState.Sent -> Loc.tr("at_value", timeHM(hs.atMillis))
                HelpState.Failed -> Loc.tr("call_directly_or_tap")
                else -> null
            }
            QuietAction(
                title = helpTitle,
                icon = if (hs is HelpState.Sent) Icons.Outlined.Check else SfIcons.map("light.beacon.max"),
                tint = p.emergency,
                sub = helpSub,
                a11yLabel = Loc.tr("need_help"),
                a11yValue = HomeA11y.helpValue(helpState, status = null),
                modifier = Modifier.weight(1f),
            ) {
                help.send()
            }
        }
    }
}

/** Two round header buttons (style, inbox) with equal size and spacing. Both only navigate (browse). */
@Composable
private fun HeaderActions(onOpenModeSettings: () -> Unit, onOpenInbox: () -> Unit) {
    val p = LocalPalette.current
    val style = LocalUiStyle.current
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        HeaderButton(
            icon = SfIcons.map("paintpalette"),
            label = Loc.tr("interface_style"),
            minTouch = style.minTouchDp.dp,
            tint = p.ink,
            background = p.surface,
            border = p.border,
            onClick = onOpenModeSettings,
        )
        HeaderButton(
            icon = SfIcons.map("bell"),
            label = Loc.tr("notifications"),
            minTouch = style.minTouchDp.dp,
            tint = p.ink,
            background = p.surface,
            border = p.border,
            onClick = onOpenInbox,
        )
    }
}

@Composable
private fun HeaderButton(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    label: String,
    minTouch: androidx.compose.ui.unit.Dp,
    tint: androidx.compose.ui.graphics.Color,
    background: androidx.compose.ui.graphics.Color,
    border: androidx.compose.ui.graphics.Color,
    onClick: () -> Unit,
) {
    androidx.compose.material3.IconButton(
        onClick = onClick,
        modifier = Modifier
            .size(minTouch)
            .background(background, CircleShape)
            .border(1.dp, border.copy(alpha = 0.35f), CircleShape),
    ) {
        Icon(icon, contentDescription = label, tint = tint)
    }
}
