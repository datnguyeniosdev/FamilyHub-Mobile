package vn.familyhug.nativeapp.core

import android.app.Activity
import androidx.compose.runtime.Composable
import androidx.compose.runtime.produceState
import androidx.compose.ui.platform.LocalContext
import androidx.window.layout.FoldingFeature
import androidx.window.layout.WindowInfoTracker

/** Resolved display features (ADR 0007): a separating fold or hinge is cut out of the layout, panes never cross it. */
data class FoldInfo(val separating: Boolean, val horizontal: Boolean) {
    companion object { val None = FoldInfo(separating = false, horizontal = false) }
}

/**
 * Reports the separating fold the OEM exposes, if any — the Compose counterpart of `MediaQuery.displayFeatures`
 * and the Flutter `ReservedRegionResolver`. Unknown geometry stays unknown: with no fold info the layout falls
 * back to the safe single-pane form (spec §3), and no hardware claim is made from it.
 */
@Composable
fun rememberFoldInfo(): FoldInfo {
    val context = LocalContext.current
    val activity = context as? Activity ?: return FoldInfo.None
    return produceState(FoldInfo.None, activity) {
        WindowInfoTracker.getOrCreate(context).windowLayoutInfo(activity).collect { layout ->
            val f = layout.displayFeatures.filterIsInstance<FoldingFeature>().firstOrNull()
            value = if (f?.isSeparating == true) {
                FoldInfo(separating = true, horizontal = f.orientation == FoldingFeature.Orientation.HORIZONTAL)
            } else {
                FoldInfo.None
            }
        }
    }.value
}
