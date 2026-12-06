package vn.familyhug.nativeapp.features.checkin

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import vn.familyhug.nativeapp.a11y.CheckInA11y
import vn.familyhug.nativeapp.core.Loc
import vn.familyhug.nativeapp.ui.Announcer
import vn.familyhug.nativeapp.ui.LocalPalette
import vn.familyhug.nativeapp.ui.LocalUiStyle
import vn.familyhug.nativeapp.ui.SfIcons

/**
 * F01. Question, one button, status line, recipients. No tabs, no SOS, no second button.
 * A result that changes in place is spoken, because nothing else tells a blind user (rule 4).
 * Port of iOS `CheckInContent`.
 */
@Composable
fun CheckInContent(
    ui: CheckInUi,
    compact: Boolean,
    maxDiameter: Dp?,
    modifier: Modifier = Modifier,
    onConfirm: () -> Unit,
    onRetryLoad: () -> Unit,
) {
    val style = LocalUiStyle.current
    val p = LocalPalette.current
    val view = LocalView.current
    val announcer = remember { Announcer(view) }
    var lastState by remember { mutableStateOf<HeroState?>(null) }
    LaunchedEffect(ui.state) {
        val prev = lastState
        lastState = ui.state
        if (prev == HeroState.Submitting) announcer.announce(CheckInA11y.announcement(ui.state))
    }
    LaunchedEffect(ui.loadFailed) {
        if (ui.loadFailed) announcer.announce(Loc.tr("a11y_could_not_load_tap"))
    }

    Column(
        modifier
            .fillMaxWidth()
            .padding(24.dp)
            .widthIn(max = 560.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        val o = ui.occurrence
        if (o != null) {
            Text(
                Loc.l(o.question),
                fontSize = (if (compact) style.sizes.title else style.sizes.display).sp,
                fontWeight = FontWeight.Bold,
                textAlign = TextAlign.Center,
                modifier = Modifier.semantics { heading() },
            )
            Spacer(Modifier.height(8.dp))
            val diameter = minOf(style.sizes.checkInDiameter.dp, maxDiameter ?: style.sizes.checkInDiameter.dp)
            HeroCheckInButton(
                state = ui.state,
                icon = SfIcons.map(o.symbol),
                label = o.actionLabel,
                diameter = diameter,
                onClick = onConfirm,
            )
            Text(
                checkInStatus(ui.state),
                fontSize = style.sizes.body.sp,
                textAlign = TextAlign.Center,
                modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite },
            )
            Text(
                Loc.tr("receives_news_value", o.recipients.joinToString(", ")),
                fontSize = style.sizes.supporting.sp,
                color = p.inkSecondary,
                textAlign = TextAlign.Center,
            )
        } else if (ui.loadFailed) {
            Button(onClick = onRetryLoad) { Text(Loc.tr("try_again")) }
        } else {
            CircularProgressIndicator(
                Modifier.semantics { contentDescription = Loc.tr("a11y_loading") },
            )
        }
    }
}

private fun checkInStatus(s: HeroState): String = when (s) {
    HeroState.Pending -> Loc.tr("tap_button_to_tell_your")
    HeroState.Submitting -> Loc.tr("sending_to_your_family")
    is HeroState.Confirmed -> Loc.tr("your_family_got_it")
    is HeroState.AlreadyConfirmed -> Loc.tr("you_have_already_checked")
    HeroState.Queued -> Loc.tr("not_sent_to_your")
    HeroState.Failed -> Loc.tr("could_not_send_tap")
    is HeroState.NotDue -> Loc.tr("not_due_yet_no")
    HeroState.Expired -> Loc.tr("check_in_time_has")
}
