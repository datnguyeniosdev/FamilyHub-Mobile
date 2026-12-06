package vn.familyhug.family_hug.wear

import org.json.JSONException
import org.json.JSONObject
import java.time.Duration
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter

/** Watch protocol v1 (docs/watch-protocol.md). Unknown keys ignored; missing or wrong `v` rejected. */

enum class CheckState(val wire: String) {
    Pending("pending"), Sending("sending"), Confirmed("confirmed"), Queued("queued"),
    Failed("failed"), AlreadyConfirmed("alreadyConfirmed"), NotDue("notDue"), Expired("expired");

    companion object {
        fun of(w: String?): CheckState? = entries.firstOrNull { it.wire == w }
    }
}

data class CheckIn(
    val occurrenceId: String, val question: String?, val actionLabel: String?,
    val state: CheckState, val confirmedAt: Instant?, val dueLabel: String?,
)
data class Worst(val name: String?, val overdueMinutes: Int)
data class FamilyCounts(
    val name: String?, val confirmed: Int, val pending: Int, val overdue: Int,
    val total: Int = confirmed + pending + overdue, val worst: Worst? = null,
)
data class CallInfo(val name: String?, val phone: String)
data class NextInfo(val time: String?, val question: String?)

data class WatchState(
    val signedIn: Boolean,
    val updatedAt: Instant? = null,
    val lang: String? = null,
    val locked: Boolean = false,
    val seesFamily: Boolean = false,
    val checkIn: CheckIn? = null,
    val family: FamilyCounts? = null,
    val call: CallInfo? = null,
    val next: NextInfo? = null,
)

const val STALE_MINUTES = 15L

/** Never present old data as live. Missing or unparsable time counts as stale. */
fun WatchState.isStale(now: Instant): Boolean =
    updatedAt == null || Duration.between(updatedAt, now) > Duration.ofMinutes(STALE_MINUTES)

fun hhmm(i: Instant): String = DateTimeFormatter.ofPattern("HH:mm").withZone(ZoneId.systemDefault()).format(i)

// JSONObject.optString returns "null" for JSON null, so go through isNull.
private fun JSONObject.str(k: String): String? = if (isNull(k)) null else optString(k).takeIf { it.isNotEmpty() }
private fun JSONObject.obj(k: String): JSONObject? = if (isNull(k)) null else optJSONObject(k)
private fun String?.instant(): Instant? = this?.let { runCatching { Instant.parse(it) }.getOrNull() }

/** Returns null when the payload must be ignored. signedIn=false yields a state with no personal data. */
fun parseState(json: String): WatchState? {
    try {
        val o = JSONObject(json)
        if (o.optInt("v", -1) != 1) return null
        if (!o.optBoolean("signedIn", false)) return WatchState(signedIn = false)

        val ci = o.obj("checkIn")?.let { c ->
            val oc = c.str("occurrenceId")
            val st = CheckState.of(c.str("state"))
            if (oc == null || st == null) return null // unknown state: reject the whole update, keep the previous one
            CheckIn(oc, c.str("question"), c.str("actionLabel"), st, c.str("confirmedAt").instant(), c.str("dueLabel"))
        }
        val sees = o.optBoolean("seesFamily", false)
        val fam = if (!sees) null else o.obj("family")?.let {
            val c = it.optInt("confirmed", 0); val p = it.optInt("pending", 0); val o = it.optInt("overdue", 0)
            val w = it.obj("worst")?.let { w -> Worst(w.str("name"), w.optInt("overdueMinutes", 0)) }
            FamilyCounts(it.str("name"), c, p, o, if (it.has("total")) it.optInt("total", c + p + o) else c + p + o, w)
        }
        val call = o.obj("call")?.let { c -> c.str("phone")?.let { CallInfo(c.str("name"), it) } }
        val next = o.obj("next")?.let { NextInfo(it.str("time"), it.str("question")) }
        return WatchState(
            signedIn = true, updatedAt = o.str("updatedAt").instant(), lang = o.str("lang"),
            locked = o.optBoolean("locked", false), seesFamily = sees,
            checkIn = ci, family = fam, call = call, next = next,
        )
    } catch (e: JSONException) {
        return null
    }
}

/** Phone reply. Android has no reply channel on MessageClient, so the phone echoes `requestId` on path /reply. */
data class Reply(val requestId: String?, val ok: Boolean, val state: String?, val reason: String?)

fun parseReply(bytes: ByteArray): Reply? = try {
    val o = JSONObject(String(bytes, Charsets.UTF_8))
    if (o.optInt("v", -1) != 1) null
    else Reply(o.str("requestId"), o.optBoolean("ok", false), o.str("state"), o.str("reason"))
} catch (e: JSONException) {
    null
}

/** One-line summary for the tile and complications. Never contains names or questions. */
data class Glance(val short: String, val long: String, val title: String?, val description: String, val stale: Boolean = false)

fun glanceFor(st: WatchState?, check: CheckState?, now: Instant): Glance {
    val s = stringsFor(st?.lang)
    if (st == null) return Glance("—", s.waiting, null, s.waiting)
    if (!st.signedIn) return Glance("—", s.openOnPhone, null, s.openOnPhone)
    val time = st.updatedAt?.let { hhmm(it) }
    if (st.isStale(now)) {
        val d = if (time == null) s.stale else s.staleAt(time)
        return Glance(s.staleShort, s.stale, time?.let { s.updated(it) }, "$d. ${s.tileLabel(check)}", stale = true)
    }
    val long = s.tileLabel(check)
    return Glance(s.short(check), long, time?.let { s.updated(it) }, if (time == null) long else "$long. ${s.updated(time)}")
}
