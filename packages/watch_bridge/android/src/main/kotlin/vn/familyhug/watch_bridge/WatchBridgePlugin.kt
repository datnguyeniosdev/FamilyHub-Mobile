package vn.familyhug.watch_bridge

import android.content.Context
import android.os.Handler
import android.os.Looper
import com.google.android.gms.wearable.DataClient
import com.google.android.gms.wearable.MessageClient
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

class WatchBridgePlugin : FlutterPlugin, MethodChannel.MethodCallHandler, EventChannel.StreamHandler,
    MessageClient.OnMessageReceivedListener {
    private lateinit var context: Context
    private lateinit var methods: MethodChannel
    private lateinit var events: EventChannel
    private var sink: EventChannel.EventSink? = null
    private val main = Handler(Looper.getMainLooper())

    // request id -> (source node id, expiry millis)
    private val pending = HashMap<String, Pair<String, Long>>()

    override fun onAttachedToEngine(b: FlutterPlugin.FlutterPluginBinding) {
        context = b.applicationContext
        methods = MethodChannel(b.binaryMessenger, "vn.familyhug/watch").also { it.setMethodCallHandler(this) }
        events = EventChannel(b.binaryMessenger, "vn.familyhug/watch/requests").also { it.setStreamHandler(this) }
    }

    override fun onDetachedFromEngine(b: FlutterPlugin.FlutterPluginBinding) {
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
        Wearable.getMessageClient(context).removeListener(this)
    }

    override fun onListen(args: Any?, s: EventChannel.EventSink?) {
        sink = s
        val c = Wearable.getMessageClient(context)
        c.removeListener(this)
        c.addListener(this)
    }

    override fun onCancel(args: Any?) {
        sink = null
        Wearable.getMessageClient(context).removeListener(this)
    }

    override fun onMessageReceived(e: MessageEvent) {
        if (e.path != "/checkin" && e.path != "/sos" && e.path != "/refresh") return
        val json = String(e.data, Charsets.UTF_8)
        val id = try { JSONObject(json).optString("requestId") } catch (_: Exception) { "" }
        if (id.isEmpty()) return // cannot be answered; drop rather than guess
        val now = System.currentTimeMillis()
        main.post {
            pending.entries.removeAll { it.value.second < now }
            pending[id] = Pair(e.sourceNodeId, now + 25_000)
            sink?.success(mapOf("id" to id, "json" to json))
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> {
                // supported = Play services Data Layer reachable (query failure => unsupported).
                Wearable.getNodeClient(context).connectedNodes
                    .addOnSuccessListener { nodes ->
                        val any = nodes.isNotEmpty()
                        // appInstalled is not checked (needs a capability); assume installed if connected.
                        result.success(mapOf(
                            "supported" to true, "paired" to any,
                            "appInstalled" to any, "reachable" to any))
                    }
                    .addOnFailureListener {
                        result.success(mapOf(
                            "supported" to false, "paired" to false,
                            "appInstalled" to false, "reachable" to false))
                    }
            }
            "publishState" -> {
                val json = call.argument<String>("json")
                    ?: return result.error("bad_args", "json required", null)
                val req = PutDataMapRequest.create("/state").apply {
                    dataMap.putString("json", json)
                    // Identical payloads are not re-delivered by the Data Layer; stamp to force a change.
                    dataMap.putLong("ts", System.currentTimeMillis())
                }.asPutDataRequest().setUrgent()
                Wearable.getDataClient(context).putDataItem(req)
                    .addOnSuccessListener { result.success(null) }
                    .addOnFailureListener { result.error("put_failed", it.message, null) }
            }
            "reply" -> {
                val id = call.argument<String>("id")
                val json = call.argument<String>("json")
                if (id == null || json == null) return result.error("bad_args", "id and json required", null)
                val p = pending.remove(id)
                if (p == null || p.second < System.currentTimeMillis()) return result.success(null)
                val body = try {
                    JSONObject(json).put("requestId", id).toString()
                } catch (_: Exception) { json }
                Wearable.getMessageClient(context)
                    .sendMessage(p.first, "/reply", body.toByteArray(Charsets.UTF_8))
                    .addOnSuccessListener { result.success(null) }
                    .addOnFailureListener { result.error("reply_failed", it.message, null) }
            }
            else -> result.notImplemented()
        }
    }
}
