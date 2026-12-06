// W02 Family Overview, W03 Next Schedule, W04 Emergency, W05 Family Call with Jetpack Glance.
// Same Gradle setup as QuickCheckInWidget.kt. Data is written by HomeWidgetPublisher (HomeWidgetPreferences).
// Spec rules: show the update time (widgets can be stale), protect sensitive text, W04 never sends by itself.
package vn.familyhug.family_hug.widgets

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetReceiver
import androidx.glance.appwidget.action.actionStartActivity
import androidx.glance.appwidget.provideContent
import androidx.glance.background
import androidx.glance.layout.Alignment
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.padding
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider
import androidx.compose.ui.graphics.Color
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter

private const val STORE = "HomeWidgetPreferences" // file used by the home_widget plugin
private val Teal = Color(0xFF005B55)
private val Red = Color(0xFFC92D2D)
private val White = Color(0xFFFFFFFF)

private fun Context.prefs() = getSharedPreferences(STORE, Context.MODE_PRIVATE)

/** Older than 15 minutes it says "Cũ": stale data must never look live. */
private fun updatedLabel(iso: String?): String =
    if (iso == null) "Chưa có dữ liệu"
    else runCatching {
        val at = Instant.parse(iso)
        val hm = DateTimeFormatter.ofPattern("HH:mm").withZone(ZoneId.systemDefault()).format(at)
        if (java.time.Duration.between(at, Instant.now()) > java.time.Duration.ofMinutes(15)) "Cũ · cập nhật $hm" else "Cập nhật $hm"
    }.getOrDefault("Chưa có dữ liệu")

private fun openApp(path: String) = actionStartActivity(Intent(Intent.ACTION_VIEW, Uri.parse("familyhug://$path")))

/** W02. Counts are published only for admins; for members the values are zero and the family name is empty. */
class FamilyOverviewWidget : GlanceAppWidget() {
    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val p = context.prefs()
        val name = p.getString("familyName", null) ?: "Family Hug"
        val ok = p.getInt("confirmedCount", 0); val wait = p.getInt("pendingCount", 0); val late = p.getInt("overdueCount", 0)
        val updated = updatedLabel(p.getString("updatedAt", null))
        provideContent {
            Column(GlanceModifier.fillMaxSize().padding(14.dp).clickable(openApp("/"))) {
                Text(name, style = TextStyle(fontSize = 16.sp, fontWeight = FontWeight.Bold))
                Row {
                    Stat("✓ $ok", "Đã xác nhận"); Stat("⏱ $wait", "Chờ"); Stat("⚠ $late", "Quá hạn") // icon + text, not colour alone
                }
                Text(updated, style = TextStyle(fontSize = 11.sp))
            }
        }
    }

    @Composable
    private fun Stat(value: String, label: String) = Column(GlanceModifier.padding(end = 12.dp)) {
        Text(value, style = TextStyle(fontSize = 20.sp, fontWeight = FontWeight.Bold))
        Text(label, style = TextStyle(fontSize = 11.sp))
    }
}

/** W03. When "hideSensitive" is true the question is not published, so the widget shows a generic line. */
class NextScheduleWidget : GlanceAppWidget() {
    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val p = context.prefs()
        val time = p.getString("nextTime", null) ?: "--:--"
        val q = p.getString("nextQuestion", null) ?: "Đến giờ xác nhận"
        val updated = updatedLabel(p.getString("updatedAt", null))
        provideContent {
            Column(GlanceModifier.fillMaxSize().padding(14.dp).clickable(openApp("/schedules"))) {
                Text("Lịch tiếp theo", style = TextStyle(fontSize = 12.sp))
                Text(time, style = TextStyle(fontSize = 34.sp, fontWeight = FontWeight.Bold, color = ColorProvider(Teal)))
                Text(q, style = TextStyle(fontSize = 14.sp))
                Text(updated, style = TextStyle(fontSize = 11.sp))
            }
        }
    }
}

/** W04. Opens Home, where the one-tap "Cần giúp" button lives. The widget never sends an alert itself. */
class EmergencyWidget : GlanceAppWidget() {
    override suspend fun provideGlance(context: Context, id: GlanceId) = provideContent {
        Column(
            GlanceModifier.fillMaxSize().background(Red).padding(14.dp).clickable(openApp("/")),
            horizontalAlignment = Alignment.CenterHorizontally, verticalAlignment = Alignment.CenterVertically,
        ) {
            Text("Cần giúp", style = TextStyle(fontSize = 20.sp, fontWeight = FontWeight.Bold, color = ColorProvider(White)))
            Text("Mở để gửi", style = TextStyle(fontSize = 12.sp, color = ColorProvider(White)))
        }
    }
}

/** W05. Opens the system dialer for the primary emergency contact. */
class FamilyCallWidget : GlanceAppWidget() {
    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val p = context.prefs()
        val name = p.getString("callName", null)
        val phone = p.getString("callPhone", null)
        val action = if (phone.isNullOrEmpty()) openApp("/settings/contacts")
        else actionStartActivity(Intent(Intent.ACTION_DIAL, Uri.parse("tel:$phone")))
        provideContent {
            Column(
                GlanceModifier.fillMaxSize().background(Teal).padding(14.dp).clickable(action),
                horizontalAlignment = Alignment.CenterHorizontally, verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(if (name.isNullOrEmpty()) "Thêm số để gọi" else "Gọi $name", style = TextStyle(fontSize = 18.sp, fontWeight = FontWeight.Bold, color = ColorProvider(White)))
            }
        }
    }
}

class FamilyOverviewReceiver : GlanceAppWidgetReceiver() { override val glanceAppWidget = FamilyOverviewWidget() }
class NextScheduleReceiver : GlanceAppWidgetReceiver() { override val glanceAppWidget = NextScheduleWidget() }
class EmergencyReceiver : GlanceAppWidgetReceiver() { override val glanceAppWidget = EmergencyWidget() }
class FamilyCallReceiver : GlanceAppWidgetReceiver() { override val glanceAppWidget = FamilyCallWidget() }
