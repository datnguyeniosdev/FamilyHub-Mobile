package vn.familyhug.nativeapp.ui

import android.provider.Settings
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** Speaks a line through TalkBack without moving focus: an in-place result must be spoken (rules R1/R4). */
class Announcer(private val view: android.view.View) {
    fun announce(text: String?) {
        if (!text.isNullOrEmpty()) view.announceForAccessibility(text)
    }
}

/** Decorative press feedback (design tokens `motion.pressScale` 0.96). Off when animations are scaled to zero. */
fun Modifier.pressScale(interactionSource: MutableInteractionSource): Modifier = composed {
    val context = LocalContext.current
    val motionOn = remember {
        Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) > 0f
    }
    if (!motionOn) return@composed this
    val pressed by interactionSource.collectIsPressedAsState()
    val scale by animateFloatAsState(
        targetValue = if (pressed) 0.96f else 1f,
        animationSpec = tween(durationMillis = 120),
        label = "pressScale",
    )
    graphicsLayer {
        scaleX = scale
        scaleY = scale
    }
}

/**
 * The quiet half-height action beside the hero (Call / Help): one tap, in place — only label, icon, tint and
 * the sub line change, and the button keeps its position and size. A rounded rectangle, not a capsule:
 * at Senior height a capsule turns into a blob. Port of iOS `QuietAction`.
 *
 * Semantics follow the iOS port: label = what the button is, value = its state, and the tap hint becomes the
 * click action label TalkBack reads ("double tap to …").
 */
@Composable
fun QuietAction(
    title: String,
    icon: ImageVector,
    tint: Color,
    modifier: Modifier = Modifier,
    sub: String? = null,
    a11yLabel: String? = null,
    a11yValue: String = "",
    hint: String = "",
    onClick: () -> Unit,
) {
    val style = LocalUiStyle.current
    val interaction = remember { MutableInteractionSource() }
    val shape = RoundedCornerShape(24.dp)
    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        modifier = modifier
            .fillMaxWidth()
            .heightIn(min = style.sizes.primaryHeight.dp)
            .clip(shape)
            .background(tint.copy(alpha = 0.16f))
            .border(BorderStroke(1.dp, tint.copy(alpha = 0.35f)), shape)
            .pressScale(interaction)
            .clickable(
                interactionSource = interaction,
                indication = androidx.compose.foundation.LocalIndication.current,
                role = androidx.compose.ui.semantics.Role.Button,
                onClickLabel = hint.ifEmpty { null },
            ) { onClick() }
            .semantics {
                a11yLabel?.let { contentDescription = it }
                if (a11yValue.isNotEmpty()) stateDescription = a11yValue
            }
            .padding(vertical = 8.dp, horizontal = 12.dp),
        verticalArrangement = androidx.compose.foundation.layout.Arrangement.Center,
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            val density = LocalDensity.current
            Icon(
                icon,
                contentDescription = null, // the visible title is the label; do not double-speak
                tint = tint,
                modifier = Modifier.size(with(density) { (style.sizes.buttonFont * 1.3f).sp.toDp() }),
            )
            Spacer(Modifier.width(8.dp))
            Text(
                title,
                fontSize = style.sizes.buttonFont.sp,
                fontWeight = FontWeight.Bold,
                textAlign = TextAlign.Center,
                color = tint,
            )
        }
        if (sub != null) {
            Text(sub, fontSize = style.sizes.supporting.sp, textAlign = TextAlign.Center, color = tint)
        }
    }
}
