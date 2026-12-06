package vn.familyhug.nativeapp.features.checkin

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import vn.familyhug.nativeapp.core.CheckInRepository
import vn.familyhug.nativeapp.ui.LocalPalette

/**
 * F01 — entered only from outside the app (notification tap, widget fallback, deep link
 * `familyhug://checkin/{id}`). Exactly one check-in CTA: no tabs, no SOS, no second CTA. Back is the only
 * navigation. Never linked from Home or from any action (rules R1).
 */
@Composable
fun FocusedCheckInScreen(id: String, repo: CheckInRepository) {
    val model: CheckInViewModel = viewModel(key = "checkin-$id") { CheckInViewModel(id, repo) }
    val ui by model.ui.collectAsStateWithLifecycle()
    LaunchedEffect(id) { model.load() }

    Surface(Modifier.fillMaxSize(), color = LocalPalette.current.page) {
        Box(Modifier.fillMaxSize().safeDrawingPadding(), contentAlignment = Alignment.Center) {
            CheckInContent(
                ui = ui,
                compact = false,
                maxDiameter = null,
                onConfirm = { model.confirm() },
                onRetryLoad = { model.load() },
            )
        }
    }
}
