// W01 Quick Check-in on Android with Jetpack Glance. Copy into app/src/main/kotlin/vn/familyhug/family_hug/widgets/
// Gradle (app): implementation("androidx.glance:glance-appwidget:1.1.1"), implementation("androidx.glance:glance-material3:1.1.1")
// and enable the Kotlin Compose compiler plugin. Register the receiver in AndroidManifest.xml (see README).
//
// Honest by construction (spec F06/F10), same rules as the iOS widget:
//  - The widget NEVER says "confirmed" by itself. "Confirmed" appears only when the app wrote checkInState = confirmed
//    after the server accepted it. A tap leaves the occurrence id in prefs ("waiting"); the app sends it with the normal
//    use case on its next run (same occurrence id => idempotent) and publishes the real result.
//  - hideSensitive: no question text on a locked/shared surface.
//  - Stale (> 15 min since the app last wrote): no button, "open the app".
//  - The widget body always opens the focused screen (F01) as the fallback. A direct action is not promised on every device.
// States: pending, queued (waiting), confirmed, failed, notDue, expired, none (no request), stale, locked.
// UNCOMPILED here (no Glance project in this repo yet): compile it in the app module first.
package vn.familyhug.family_hug.widgets

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.Button
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.action.ActionParameters
import androidx.glance.action.actionParametersOf
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetReceiver
import androidx.glance.appwidget.action.ActionCallback
import androidx.glance.appwidget.action.actionRunCallback
import androidx.glance.appwidget.action.actionStartActivity
import androidx.glance.appwidget.provideContent
import androidx.glance.appwidget.updateAll
import androidx.glance.layout.Column
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.padding
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import java.time.Duration
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter

private const val PREFS = "HomeWidgetPreferences" // file used by the home_widget plugin
private val STALE_AFTER: Duration = Duration.ofMinutes(15)

private data class Quick(
    val state: String,          // pending | confirmed | alreadyConfirmed | queued | failed | notDue | expired | "" (none)
    val question: String,
    val label: String,
    val occurrenceId: String?,
    val confirmedAt: Instant?,
    val dueLabel: String,
    val updatedAt: Instant?,
    val hideSensitive: Boolean,
) {
    /** Never written = old, never live. */
    fun isStale(now: Instant = Instant.now()): Boolean =
        updatedAt == null || Duration.between(updatedAt, now) > STALE_AFTER
}

private fun time(i: Instant?): String =
    if (i == null) "" else DateTimeFormatter.ofPattern("HH:mm").withZone(ZoneId.systemDefault()).format(i)

private fun parse(s: String?): Instant? = s?.let { runCatching { Instant.parse(it) }.getOrNull() }

class QuickCheckInWidget : GlanceAppWidget() {
    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val p = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val q = Quick(
            state = p.getString("checkInState", "") ?: "",
            question = p.getString("question", "") ?: "",
            label = p.getString("actionLabel", "Xác nhận") ?: "Xác nhận",
            occurrenceId = p.getString("occurrenceId", null)?.takeIf { it.isNotEmpty() }, // "" = not set
            confirmedAt = parse(p.getString("confirmedAt", null)),
            dueLabel = p.getString("dueLabel", "") ?: "",
            updatedAt = parse(p.getString("updatedAt", null)),
            hideSensitive = if (p.contains("hideSensitive")) p.getBoolean("hideSensitive", true) else true, // default: protect
        )
        provideContent { Content(q) }
    }

    @Composable
    private fun Content(q: Quick) {
        val open = actionStartActivity(Intent(Intent.ACTION_VIEW, Uri.parse("familyhug:///checkin/${q.occurrenceId ?: ""}")))
        Column(GlanceModifier.fillMaxSize().padding(14.dp).clickable(open)) {
            Text(
                if (q.hideSensitive || q.state.isEmpty()) "Đến giờ xác nhận" else q.question,
                style = TextStyle(fontSize = 16.sp, fontWeight = FontWeight.Bold),
            )
            val id = q.occurrenceId
            when {
                q.state.isEmpty() || id == null -> Text("Không có yêu cầu")                       // none
                q.isStale() -> Text("Dữ liệu cũ. Mở ứng dụng để cập nhật.")                      // stale: no button
                q.state == "pending" -> Button(
                    if (q.hideSensitive) "Xác nhận" else q.label,
                    actionRunCallback<ConfirmCallback>(actionParametersOf(ConfirmCallback.ID to id)),
                )
                q.state == "queued" -> Text("Chờ gửi. Mở ứng dụng để hoàn tất.")                  // waiting / offline
                q.state == "confirmed" || q.state == "alreadyConfirmed" ->
                    Text(if (q.confirmedAt == null) "Đã xác nhận" else "Đã xác nhận lúc ${time(q.confirmedAt)}")
                q.state == "failed" -> Text("Chưa gửi được. Mở ứng dụng để thử lại.")
                q.state == "notDue" -> Text(if (q.dueLabel.isEmpty()) "Chưa đến giờ" else "Chưa đến giờ. Mở lúc ${q.dueLabel}")
                q.state == "expired" -> Text("Không còn cần nữa")
                else -> Text("Mở ứng dụng")
            }
            Text(
                if (q.updatedAt == null) "Chưa có dữ liệu" else "Cập nhật ${time(q.updatedAt)}",
                style = TextStyle(fontSize = 11.sp),
            )
        }
    }
}

/**
 * Tap on the button. It does NOT confirm anything: it records the request and shows "waiting".
 * The app sends it with the normal use case on its next run (same occurrence id => idempotent).
 */
class ConfirmCallback : ActionCallback {
    override suspend fun onAction(context: Context, glanceId: GlanceId, parameters: ActionParameters) {
        val id = parameters[ID] ?: return
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString("pendingConfirmId", id)
            .putString("checkInState", "queued") // "waiting for the app", never "confirmed"
            .apply()
        QuickCheckInWidget().updateAll(context)
    }
    companion object { val ID = ActionParameters.Key<String>("occurrenceId") }
}

class QuickCheckInReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = QuickCheckInWidget()
}
