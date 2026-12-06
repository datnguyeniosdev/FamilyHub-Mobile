package vn.familyhug.family_hug.wear

import android.content.ComponentName
import android.content.Context
import android.net.Uri
import android.os.VibrationEffect
import android.os.Vibrator
import androidx.wear.tiles.TileService
import androidx.wear.watchface.complications.datasource.ComplicationDataSourceUpdateRequester
import com.google.android.gms.tasks.Task
import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.Wearable
import com.google.android.gms.wearable.WearableListenerService
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withTimeoutOrNull
import org.json.JSONObject
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

enum class SosState { Idle, Sending, Sent, Failed }
data class Sos(val state: SosState, val reason: String? = null)

/** What the check-in button shows: the phone's state, or this watch's own in-flight/just-finished request. */
data class CheckView(val occurrenceId: String, val state: CheckState, val reason: String? = null)

/**
 * Wearable Data Layer link to the phone (docs/watch-protocol.md).
 *  - State in: [StateListenerService] gets DataClient items at `/state` (string key `json`) and calls [onStateJson].
 *  - Requests out: MessageClient.sendMessage(phoneNode, "/checkin" | "/sos" | "/refresh", json).
 *  - Replies: MessageClient has no reply channel, so the phone answers on `/reply` with the same `requestId`;
 *    [request] registers a deferred per requestId and waits up to [REPLY_TIMEOUT_MS].
 * Only the latest state JSON is stored, and only while signed in.
 */
object PhoneLink {
    private const val PREFS = "watch_state"
    private const val KEY = "json"
    const val REPLY_TIMEOUT_MS = 10_000L
    private const val RETRY_DELAY_MS = 3_000L
    private const val SOS_SENT_SHOWN_MS = 30_000L
    private val CHECKIN_REPLIES = setOf(
        CheckState.Confirmed, CheckState.AlreadyConfirmed, CheckState.Queued, CheckState.Failed,
        CheckState.Expired, CheckState.NotDue,
    )

    private lateinit var app: Context
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)

    private val _state = MutableStateFlow<WatchState?>(null) // null = nothing received yet
    val state: StateFlow<WatchState?> = _state

    private val _local = MutableStateFlow<CheckView?>(null)
    val check: StateFlow<CheckView?> = combine(_state, _local) { s, l ->
        val ci = s?.checkIn
        when {
            ci == null -> null
            l != null && l.occurrenceId == ci.occurrenceId -> l
            else -> CheckView(ci.occurrenceId, ci.state)
        }
    }.stateIn(scope, SharingStarted.Eagerly, null)

    private val _sos = MutableStateFlow(Sos(SosState.Idle))
    val sos: StateFlow<Sos> = _sos

    /** null = unknown, false = the last request got no answer. */
    private val _reachable = MutableStateFlow<Boolean?>(null)
    val reachable: StateFlow<Boolean?> = _reachable

    private val pending = ConcurrentHashMap<String, CompletableDeferred<Reply>>()
    private val checkBusy = AtomicBoolean(false)
    private val sosBusy = AtomicBoolean(false)

    @Synchronized
    fun init(context: Context) {
        if (::app.isInitialized) return
        app = context.applicationContext
        prefs().getString(KEY, null)?.let(::parseState)?.takeIf { it.signedIn }?.let { _state.value = it }
        scope.launch { loadFromDataLayer() }
    }

    private fun prefs() = app.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    // ---- state in -------------------------------------------------------------------------------------------

    fun onStateJson(json: String) {
        val st = parseState(json) ?: return
        val cur = _state.value
        if (st.signedIn) {
            // Latest wins; ignore an older update that arrives late.
            val a = st.updatedAt
            val b = cur?.updatedAt
            if (cur != null && cur.signedIn && a != null && b != null && a.isBefore(b)) return
            prefs().edit().putString(KEY, json).apply()
        } else {
            wipeLocal() // signed out: no personal data survives
        }
        _state.value = st
        if (!checkBusy.get()) _local.value = null // the phone is the truth again
        updateSurfaces()
    }

    /** The phone removed the item (app uninstalled / unpaired): forget everything. */
    fun onStateDeleted() {
        wipeLocal()
        _state.value = null
        updateSurfaces()
    }

    private fun wipeLocal() {
        prefs().edit().clear().apply()
        _local.value = null
        _sos.value = Sos(SosState.Idle)
    }

    private suspend fun loadFromDataLayer() {
        try {
            val buf = Wearable.getDataClient(app).getDataItems(Uri.Builder().scheme("wear").path("/state").build()).await()
            try {
                for (item in buf) DataMapItem.fromDataItem(item).dataMap.getString("json")?.let(::onStateJson)
            } finally {
                buf.release()
            }
        } catch (e: Exception) {
            // Data Layer unavailable: keep the cached state, it is marked stale by its own timestamp.
        }
    }

    private fun updateSurfaces() {
        runCatching { TileService.getUpdater(app).requestUpdate(FamilyTileService::class.java) }
        runCatching {
            ComplicationDataSourceUpdateRequester
                .create(app, ComponentName(app, CheckInComplicationService::class.java))
                .requestUpdateAll()
        }
    }

    // ---- requests out ---------------------------------------------------------------------------------------

    fun onReplyBytes(bytes: ByteArray) {
        val r = parseReply(bytes) ?: return
        r.requestId?.let { pending[it]?.complete(r) }
    }

    private suspend fun phoneNode(): String? {
        val nodes = Wearable.getNodeClient(app).connectedNodes.await()
        return (nodes.firstOrNull { it.isNearby } ?: nodes.firstOrNull())?.id
    }

    private fun body(action: String, id: String, occurrenceId: String? = null) =
        JSONObject().put("v", 1).put("action", action).put("requestId", id)
            .also { if (occurrenceId != null) it.put("occurrenceId", occurrenceId) }

    /** One send + wait for the matching reply. Null = no phone, send failed, or no reply within 10 s. */
    private suspend fun request(path: String, json: JSONObject, id: String): Reply? {
        val waiter = CompletableDeferred<Reply>()
        pending[id] = waiter
        try {
            val node = phoneNode() ?: return null
            Wearable.getMessageClient(app).sendMessage(node, path, json.toString().toByteArray(Charsets.UTF_8)).await()
            return withTimeoutOrNull(REPLY_TIMEOUT_MS) { waiter.await() }
        } catch (e: kotlinx.coroutines.CancellationException) {
            throw e
        } catch (e: Exception) {
            return null
        } finally {
            pending.remove(id)
        }
    }

    fun refresh() {
        scope.launch {
            val id = UUID.randomUUID().toString()
            val r = request("/refresh", body("refresh", id), id)
            _reachable.value = r != null
        }
    }

    /** Check-in: single tap, honest states. May be retried once with the same requestId (the phone de-duplicates). */
    fun checkIn() {
        val ci = _state.value?.checkIn ?: return
        val cur = check.value?.state
        if (cur != CheckState.Pending && cur != CheckState.Failed) return
        if (!checkBusy.compareAndSet(false, true)) return // second tap while sending is ignored
        _local.value = CheckView(ci.occurrenceId, CheckState.Sending)
        updateSurfaces()
        scope.launch {
            try {
                val id = UUID.randomUUID().toString()
                val json = body("checkin", id, ci.occurrenceId)
                var r = request("/checkin", json, id)
                if (r == null) {
                    _local.value = CheckView(ci.occurrenceId, CheckState.Queued) // "Waiting for connection": a real retry follows
                    delay(RETRY_DELAY_MS)
                    r = request("/checkin", json, id)
                }
                _reachable.value = r != null
                val st = r?.state?.let(CheckState::of)
                val view = when {
                    r == null -> CheckView(ci.occurrenceId, CheckState.Failed, "network")
                    !r.ok || st == null || st !in CHECKIN_REPLIES -> CheckView(ci.occurrenceId, CheckState.Failed, r.reason)
                    else -> CheckView(ci.occurrenceId, st, r.reason)
                }
                _local.value = view
                if (view.state == CheckState.Confirmed) haptic()
            } finally {
                checkBusy.set(false)
                updateSurfaces()
            }
        }
    }

    /** SOS: one attempt, never retried, never queued (an old SOS must not go out later). */
    fun sos() {
        val s = _sos.value.state
        if (s == SosState.Sending || s == SosState.Sent) return
        if (!sosBusy.compareAndSet(false, true)) return
        _sos.value = Sos(SosState.Sending)
        scope.launch {
            try {
                val id = UUID.randomUUID().toString()
                val r = request("/sos", body("sos", id), id)
                _reachable.value = r != null
                if (r != null && r.ok && r.state == "sent") {
                    _sos.value = Sos(SosState.Sent)
                    haptic()
                } else {
                    _sos.value = Sos(SosState.Failed, r?.reason ?: "network")
                }
            } finally {
                sosBusy.set(false)
            }
            delay(SOS_SENT_SHOWN_MS)
            if (_sos.value.state == SosState.Sent) _sos.value = Sos(SosState.Idle)
        }
    }

    private fun haptic() {
        runCatching {
            app.getSystemService(Vibrator::class.java)?.vibrate(VibrationEffect.createPredefined(VibrationEffect.EFFECT_CLICK))
        }
    }

    private suspend fun <T> Task<T>.await(): T = suspendCancellableCoroutine { c ->
        addOnSuccessListener { c.resume(it) }
        addOnFailureListener { c.resumeWithException(it) }
        addOnCanceledListener { c.cancel() }
    }
}

/** Delivers Data Layer events to [PhoneLink] even when the UI is not open (keeps the tile and complication fresh). */
class StateListenerService : WearableListenerService() {
    override fun onCreate() {
        super.onCreate()
        PhoneLink.init(applicationContext)
    }

    override fun onDataChanged(events: DataEventBuffer) {
        for (e in events) {
            if (e.dataItem.uri.path != "/state") continue
            if (e.type == DataEvent.TYPE_DELETED) PhoneLink.onStateDeleted()
            else DataMapItem.fromDataItem(e.dataItem).dataMap.getString("json")?.let(PhoneLink::onStateJson)
        }
    }

    override fun onMessageReceived(event: MessageEvent) {
        if (event.path == "/reply") PhoneLink.onReplyBytes(event.data)
    }
}
