package vn.familyhug.nativeapp.core

/**
 * In-app copy. Vietnamese is the source language (CLAUDE.md); keys mirror the iOS
 * `FamilyHug/Localizable.xcstrings` so both platforms stay in sync. English comes later, like `lib/shared/en.dart`.
 */
object Loc {
    private val vi: Map<String, String> = mapOf(
        // Tabs (Shell)
        "nav_home" to "Trang chủ",
        "routines" to "Lịch",
        "family" to "Gia đình",
        "history" to "Lịch sử",
        "settings_title" to "Cài đặt",
        // Header actions
        "interface_style" to "Kiểu giao diện",
        "notifications" to "Thông báo",
        // Interface style (mode settings) — labels and one-line descriptions from iOS ModeSettingsView
        "standard" to "Tiêu chuẩn",
        "senior" to "Người lớn tuổi",
        "kids" to "Trẻ em",
        "all_features_navigation_bar" to "Đầy đủ chức năng, thanh điều hướng phía dưới",
        "very_large_text_one" to "Chữ rất lớn, một nút tròn to ở giữa màn hình",
        "bright_colors_big_buttons" to "Màu tươi, nút lớn, ít chữ",
        "a11y_value_style_selected" to "Đã chọn kiểu giao diện %@",
        // Home (E01)
        "good_morning" to "Chào buổi sáng",
        "hi_value" to "Chào %@!",
        "call_value" to "Gọi %@",
        "add_number" to "Thêm số",
        "a11y_double_tap_to_start" to "Chạm hai lần để mở cuộc gọi",
        "need_help" to "Cần giúp",
        // Check-in hero (F01)
        "tap_once" to "Chạm một lần",
        "sending_progress" to "Đang gửi…",
        "reported" to "Đã báo",
        "could_not_send" to "Chưa gửi được",
        "tap_to_send_again" to "Chạm để gửi lại",
        "tap_to_try_again" to "Chạm để thử lại",
        "not_due_yet" to "Chưa đến giờ",
        "not_time_yet_opens" to "Chưa đến giờ, mở lúc %@",
        "opens_at_value" to "Mở lúc %@",
        "status_overdue" to "Đã quá hạn",
        "tap_button_to_tell_your" to "Chạm nút để báo cho gia đình.",
        "sending_to_your_family" to "Đang gửi tới gia đình…",
        "your_family_got_it" to "Gia đình đã nhận.",
        "you_have_already_checked" to "Bạn đã báo rồi.",
        "not_sent_to_your" to "Chưa gửi tới gia đình. Sẽ gửi lại khi có mạng.",
        "could_not_send_tap" to "Chưa gửi được. Chạm để thử lại.",
        "check_in_time_has" to "Đã quá hạn xác nhận.",
        "not_due_yet_no" to "Chưa đến giờ. Chưa cần xác nhận lúc này.",
        "receives_news_value" to "Người nhận tin: %@",
        "nothing_to_confirm_right" to "Chưa có việc cần xác nhận lúc này.",
        "try_again" to "Thử lại",
        "a11y_loading" to "Đang tải",
        "a11y_could_not_load_tap" to "Không tải được. Chạm Thử lại để tải lại.",
        // Help (SOS): one tap, in place, never queued
        "sending" to "Đang gửi",
        "family_notified" to "Đã báo gia đình",
        "call_directly_or_tap" to "Hãy gọi trực tiếp, hoặc chạm để thử lại",
        "at_value" to "lúc %@",
        "double_tap_to_tell_your" to "Chạm hai lần để báo cho gia đình bạn cần giúp",
        "call_directly_or_double" to "Hãy gọi trực tiếp, hoặc chạm hai lần để thử lại",
        "family_told_value" to "Đã báo gia đình, %@",
        // Spoken in place when a send finishes (TalkBack)
        "sending_your_request_for" to "Đang gửi yêu cầu giúp.",
        "your_family_has_been" to "Đã báo gia đình bạn cần giúp.",
        "could_not_send_please" to "Chưa gửi được. Hãy gọi trực tiếp cho người thân.",
        "reported_your_family_got" to "Đã báo. Gia đình đã nhận.",
        "not_sent_will_be" to "Chưa gửi được, sẽ gửi lại khi có mạng",
        "double_tap_to_tell" to "Chạm hai lần để báo cho gia đình",
        "double_tap_to_send" to "Chạm hai lần để gửi lại",
        "double_tap_to_try" to "Chạm hai lần để thử lại",
    )

    /** `%@` placeholders are filled in order, like the Swift formatter. */
    fun tr(key: String, vararg args: Any?): String {
        var s = vi[key] ?: key
        for (a in args) s = s.replaceFirst("%@", a.toString())
        return s
    }

    /** Localizes a string that comes from data (demo questions are stored already localized). */
    fun l(text: String): String = text
}

/** Short time label, like the iOS `FHTime.hm`. */
internal fun timeHM(millis: Long): String =
    java.text.SimpleDateFormat("HH:mm", java.util.Locale.getDefault()).format(java.util.Date(millis))
