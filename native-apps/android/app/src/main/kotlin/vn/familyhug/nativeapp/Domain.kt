package vn.familyhug.nativeapp

import kotlinx.coroutines.delay

enum class OccurrenceStatus { Pending, Confirmed, Expired, Cancelled, NotDue }

/** One scheduled ask. Confirming twice is harmless (BR-03). */
data class Occurrence(
    val id: String,
    val question: String,
    val actionLabel: String,
    val recipients: List<String>,
    val status: OccurrenceStatus,
    /** Server receive time. Never taken from the device clock (BR-04). */
    val confirmedAtMillis: Long? = null,
    val dueLabel: String? = null,
)

class OfflineException : Exception()
class ExpiredException : Exception()
class NotFoundException : Exception()

interface CheckInRepository {
    suspend fun fetch(id: String): Occurrence
    suspend fun confirm(id: String): Long
}

/** Development adapter with the same demo data as the Flutter app. Replace with HTTP when the contract is approved. */
class InMemoryCheckInRepository(private val latencyMs: Long = 700) : CheckInRepository {
    @Volatile var offline = false
    private val store = mutableMapOf(
        "oc-demo" to Occurrence("oc-demo", "Hôm nay bà có khỏe không?", "Tôi vẫn khỏe", listOf("Mẹ Hà", "Bố Minh"), OccurrenceStatus.Pending),
        "oc-early" to Occurrence("oc-early", "Con đã đến trường chưa?", "Đã đến trường", listOf("Mẹ Hà"), OccurrenceStatus.NotDue, dueLabel = "13:00"),
        "oc-old" to Occurrence("oc-old", "Bạn đã uống thuốc chưa?", "Đã uống thuốc", listOf("Mẹ Hà"), OccurrenceStatus.Expired),
    )

    override suspend fun fetch(id: String): Occurrence {
        delay(latencyMs)
        return store[id] ?: throw NotFoundException()
    }

    override suspend fun confirm(id: String): Long {
        delay(latencyMs)
        if (offline) throw OfflineException()
        val o = store[id] ?: throw NotFoundException()
        if (o.status == OccurrenceStatus.Expired) throw ExpiredException()
        o.confirmedAtMillis?.let { return it }
        val now = System.currentTimeMillis()
        store[id] = o.copy(status = OccurrenceStatus.Confirmed, confirmedAtMillis = now)
        return now
    }
}
