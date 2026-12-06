package vn.familyhug.family_hug.wear

import java.util.Locale

/** Vietnamese + English by the state's `lang`. Wording matches the phone app; lines marked (new) exist only on the watch. */
class Strings(private val vi: Boolean) {
    private fun t(v: String, e: String) = if (vi) v else e

    val imOk = t("Tôi vẫn khỏe", "I'm OK")
    val needHelp = t("Cần giúp", "Need help")
    val confirmed = t("Đã xác nhận", "Confirmed")
    val waiting = t("Chờ kết nối", "Waiting for connection")
    val tryAgain = t("Thử lại", "Try again")
    val notDue = t("Chưa đến giờ", "Not due yet")
    val expired = t("Không còn cần nữa", "No longer needed")

    // (new)
    val sending = t("Đang gửi…", "Sending…")
    val alreadyConfirmed = t("Đã xác nhận trước đó", "Already confirmed")
    val tapToConfirm = t("Chạm để xác nhận", "Tap to confirm")
    val notReachable = t("Điện thoại không kết nối", "Phone not reachable")
    val couldNotSend = t("Không gửi được. Hãy gọi trực tiếp.", "Could not send. Call directly.")
    val sosIdle = t("Chạm một lần để báo cho gia đình", "One tap alerts your family")
    val sent = t("Đã gửi", "Sent")
    val helpSent = t("Đã gửi yêu cầu giúp đỡ", "Help request sent")
    val call = t("Gọi", "Call")
    fun callName(n: String) = t("Gọi $n", "Call $n")
    val cannotDial = t("Không mở được trình quay số", "Could not open the dialer")
    val openOnPhone = t("Mở Family Hug trên điện thoại", "Open Family Hug on your phone")
    val refresh = t("Làm mới", "Refresh")
    val hidden = t("Nội dung đang ẩn", "Content hidden")
    val noRequest = t("Chưa có yêu cầu", "No request")
    val stale = t("Dữ liệu cũ", "Out of date")
    val pending = t("Chờ", "Waiting")
    val overdue = t("Quá hạn", "Overdue")
    val done = t("hoàn thành", "done")
    val nobodyOverdue = t("Không có ai quá hạn", "Nobody overdue")
    fun overdueCount(n: Int) = t("$n quá hạn", "$n overdue")
    fun duration(m: Int) = when {
        m < 60 -> t("$m phút", "$m min")
        m % 60 == 0 -> t("${m / 60} giờ", "${m / 60} h")
        else -> t("${m / 60} giờ ${m % 60}", "${m / 60} h ${m % 60}")
    }
    fun barLabel(d: Int, w: Int, o: Int, total: Int) =
        t("$d hoàn thành, $w chờ, $o quá hạn trên tổng $total", "$d done, $w waiting, $o overdue of $total")
    fun updated(time: String) = t("Cập nhật $time", "Updated $time")
    fun next(time: String) = t("Tiếp theo $time", "Next $time")
    fun staleAt(time: String) = t("Dữ liệu cũ, cập nhật $time", "Out of date, updated $time")

    /** Big-button label. */
    fun label(cs: CheckState?): String = when (cs) {
        null -> noRequest
        CheckState.Pending -> imOk
        CheckState.Sending -> sending
        CheckState.Confirmed, CheckState.AlreadyConfirmed -> confirmed
        CheckState.Queued -> waiting
        CheckState.Failed -> tryAgain
        CheckState.NotDue -> notDue
        CheckState.Expired -> expired
    }

    /** Tile / long complication line. */
    fun tileLabel(cs: CheckState?): String = when (cs) {
        CheckState.Pending -> t("Chờ xác nhận", "Check-in due")
        CheckState.Failed -> notReachable
        else -> label(cs)
    }

    /** Short complication text. */
    fun short(cs: CheckState?): String = when (cs) {
        null -> "—"
        CheckState.Pending -> t("Chờ", "Due")
        CheckState.Sending, CheckState.Queued -> "…"
        CheckState.Confirmed, CheckState.AlreadyConfirmed -> t("Xong", "Done")
        CheckState.Failed -> t("Lỗi", "Error")
        CheckState.NotDue -> t("Sau", "Later")
        CheckState.Expired -> t("Hết", "Over")
    }

    val staleShort = t("Cũ", "Old")
}

fun stringsFor(lang: String?): Strings =
    Strings(if (lang == null) Locale.getDefault().language == "vi" else lang.startsWith("vi"))
