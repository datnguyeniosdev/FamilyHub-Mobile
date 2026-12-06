package vn.familyhug.nativeapp.features.checkin

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Check
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material.icons.outlined.Refresh
import androidx.compose.material.icons.outlined.Schedule
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.foundation.LocalIndication
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import vn.familyhug.nativeapp.a11y.CheckInA11y
import vn.familyhug.nativeapp.core.Loc
import vn.familyhug.nativeapp.ui.Brand
import vn.familyhug.nativeapp.ui.LocalPalette
import vn.familyhug.nativeapp.ui.LocalUiStyle
import vn.familyhug.nativeapp.ui.pressScale

/**
 * The one big check-in button: raised base, recessed ring, dark teal face. Same on every screen it appears.
 * Port of iOS `HeroCheckInButton`. Only pending/failed/queued accept a tap; inactive states keep their own
 * colour and stay readable to TalkBack instead of being greyed out. label = what it is, value = its state,
 * the per-state hint becomes the click action label.
 */
@OptIn(androidx.compose.foundation.ExperimentalFoundationApi::class)
@Composable
fun HeroCheckInButton(
    state: HeroState,
    icon: ImageVector,
    label: String,
    diameter: Dp,
    modifier: Modifier = Modifier,
    onClick: () -> Unit,
) {
    val p = LocalPalette.current
    val style = LocalUiStyle.current
    val active = state == HeroState.Pending || state == HeroState.Failed || state == HeroState.Queued
    val face = when (state) {
        is HeroState.Confirmed, is HeroState.AlreadyConfirmed -> p.success
        HeroState.Expired, is HeroState.NotDue -> Brand.Muted
        HeroState.Queued, HeroState.Failed -> Brand.Retry
        HeroState.Pending, HeroState.Submitting -> p.primary
    }
    val faceIsPrimary = state == HeroState.Pending || state == HeroState.Submitting
    val onFace = if (faceIsPrimary) p.onPrimary else Color.White
    val symbol = when (state) {
        is HeroState.Confirmed, is HeroState.AlreadyConfirmed -> Icons.Outlined.Check
        HeroState.Queued, HeroState.Failed -> Icons.Outlined.Refresh
        is HeroState.NotDue -> Icons.Outlined.Schedule
        HeroState.Expired -> Icons.Outlined.Close
        HeroState.Pending, HeroState.Submitting -> icon
    }
    val (title, sub) = heroText(state, label)
    val interaction = remember { MutableInteractionSource() }

    Box(
        modifier
            .size(diameter)
            .pressScale(interaction)
            .clip(CircleShape)
            .clickable(
                interactionSource = interaction,
                indication = LocalIndication.current,
                role = Role.Button,
                onClickLabel = CheckInA11y.hint(state).ifEmpty { null },
            ) { if (active) onClick() }
            .semantics(mergeDescendants = true) {
                role = Role.Button
                contentDescription = CheckInA11y.label(label) // label = what the button is
                stateDescription = CheckInA11y.value(state) // value = its state
            },
    ) {
        Box(Modifier.matchParentSize().shadow(8.dp, CircleShape).background(p.sage, CircleShape))
        Box(Modifier.matchParentSize().padding(diameter * 0.045f).background(Color.Black.copy(alpha = 0.12f), CircleShape))
        Box(Modifier.matchParentSize().padding(diameter * 0.075f).background(face, CircleShape))
        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center,
            modifier = Modifier.matchParentSize().padding(diameter * 0.16f),
        ) {
            if (state == HeroState.Submitting) {
                CircularProgressIndicator(
                    color = onFace,
                    modifier = Modifier.size(diameter * 0.2f),
                    strokeWidth = 3.dp,
                )
            } else {
                Icon(symbol, contentDescription = null, tint = onFace, modifier = Modifier.size(diameter * 0.2f))
            }
            Spacer(Modifier.height(6.dp))
            // Step-based auto size: the button shrinks on short windows, so the words shrink with it instead
            // of being clipped — the hero never uses FittedBox-style whole-canvas scaling (spec §5).
            BasicText(
                title,
                autoSize = TextAutoSize.StepBased(minFontSize = 14.sp, maxFontSize = style.sizes.title.sp, stepSize = 1.sp),
                style = TextStyle(
                    color = onFace,
                    fontWeight = FontWeight.Bold,
                    textAlign = TextAlign.Center,
                    lineHeight = style.sizes.title.sp * 1.15f,
                ),
                maxLines = 2,
                modifier = Modifier.fillMaxWidth(),
            )
            if (sub.isNotEmpty()) {
                BasicText(
                    sub,
                    autoSize = TextAutoSize.StepBased(minFontSize = 11.sp, maxFontSize = style.sizes.body.sp, stepSize = 1.sp),
                    style = TextStyle(color = onFace, textAlign = TextAlign.Center),
                    maxLines = 2,
                    modifier = Modifier.fillMaxWidth(),
                )
            }
        }
    }
}

private fun heroText(state: HeroState, label: String): Pair<String, String> = when (state) {
    HeroState.Pending -> Loc.l(label) to Loc.tr("tap_once")
    HeroState.Submitting -> Loc.tr("sending_progress") to ""
    is HeroState.Confirmed, is HeroState.AlreadyConfirmed -> Loc.tr("reported") to "" // the status line says who got it
    HeroState.Queued -> Loc.tr("could_not_send") to Loc.tr("tap_to_send_again")
    HeroState.Failed -> Loc.tr("could_not_send") to Loc.tr("tap_to_try_again")
    is HeroState.NotDue -> Loc.tr("not_due_yet") to (state.at?.let { Loc.tr("opens_at_value", it) } ?: "")
    HeroState.Expired -> Loc.tr("status_overdue") to ""
}
