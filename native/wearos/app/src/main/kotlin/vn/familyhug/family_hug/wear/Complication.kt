package vn.familyhug.family_hug.wear

import android.app.PendingIntent
import android.content.Intent
import androidx.wear.watchface.complications.data.ComplicationData
import androidx.wear.watchface.complications.data.ComplicationType
import androidx.wear.watchface.complications.data.LongTextComplicationData
import androidx.wear.watchface.complications.data.NoDataComplicationData
import androidx.wear.watchface.complications.data.PlainComplicationText
import androidx.wear.watchface.complications.data.ShortTextComplicationData
import androidx.wear.watchface.complications.datasource.ComplicationRequest
import androidx.wear.watchface.complications.datasource.SuspendingComplicationDataSourceService
import java.time.Instant

/** SHORT_TEXT / LONG_TEXT: the check-in state. Never shows names, so it is the same locked or unlocked. */
class CheckInComplicationService : SuspendingComplicationDataSourceService() {

    override fun getPreviewData(type: ComplicationType): ComplicationData? {
        val s = stringsFor(null)
        return build(type, Glance(s.short(CheckState.Confirmed), s.confirmed, null, s.confirmed))
    }

    override suspend fun onComplicationRequest(request: ComplicationRequest): ComplicationData? {
        PhoneLink.init(applicationContext)
        val g = glanceFor(PhoneLink.state.value, PhoneLink.check.value?.state, Instant.now())
        return build(request.complicationType, g)
    }

    private fun build(type: ComplicationType, g: Glance): ComplicationData? {
        val tap = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val desc = PlainComplicationText.Builder(g.description).build()
        return when (type) {
            ComplicationType.SHORT_TEXT ->
                ShortTextComplicationData.Builder(PlainComplicationText.Builder(g.short).build(), desc).setTapAction(tap).build()
            ComplicationType.LONG_TEXT ->
                LongTextComplicationData.Builder(PlainComplicationText.Builder(g.long).build(), desc)
                    .also { b -> g.title?.let { b.setTitle(PlainComplicationText.Builder(it).build()) } }
                    .setTapAction(tap).build()
            else -> NoDataComplicationData()
        }
    }
}
