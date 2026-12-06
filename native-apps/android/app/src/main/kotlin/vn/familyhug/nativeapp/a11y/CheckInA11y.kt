package vn.familyhug.nativeapp.a11y

import vn.familyhug.nativeapp.core.Loc
import vn.familyhug.nativeapp.features.checkin.HeroState
import vn.familyhug.nativeapp.features.checkin.HelpState

/**
 * Spoken text for the check-in and Help buttons, built here so it can be unit tested.
 * Everything returned is already in the app language. Port of iOS `CheckInA11y` / `HomeA11y`.
 *
 * Mapping notes (Compose): the label goes to `contentDescription`, the state to `stateDescription`,
 * the hint to the click action label when TalkBack reads it.
 */
object CheckInA11y {
    fun label(actionLabel: String): String = Loc.l(actionLabel)

    /** The state, spoken after the label. Empty while waiting for a tap (the hint says what to do). */
    fun value(s: HeroState): String = when (s) {
        HeroState.Pending -> ""
        HeroState.Submitting -> Loc.tr("sending")
        is HeroState.Confirmed, is HeroState.AlreadyConfirmed -> Loc.tr("reported")
        HeroState.Queued -> Loc.tr("not_sent_will_be")
        HeroState.Failed -> Loc.tr("could_not_send")
        is HeroState.NotDue -> s.at?.let { Loc.tr("not_time_yet_opens", it) } ?: Loc.tr("not_due_yet")
        HeroState.Expired -> Loc.tr("status_overdue")
    }

    fun hint(s: HeroState): String = when (s) {
        HeroState.Pending -> Loc.tr("double_tap_to_tell")
        HeroState.Queued -> Loc.tr("double_tap_to_send")
        HeroState.Failed -> Loc.tr("double_tap_to_try")
        else -> ""
    }

    /** Spoken once when a send finishes (never for the first load). Null = stay quiet. */
    fun announcement(s: HeroState): String? = when (s) {
        is HeroState.Confirmed -> Loc.tr("reported_your_family_got")
        HeroState.Queued -> Loc.tr("not_sent_to_your")
        HeroState.Failed -> Loc.tr("could_not_send_tap")
        HeroState.Expired -> Loc.tr("check_in_time_has")
        is HeroState.NotDue -> Loc.tr("not_due_yet_no")
        else -> null
    }
}

object HomeA11y {
    fun helpValue(s: HelpState, status: String?): String = when (s) {
        HelpState.Idle -> ""
        HelpState.Sending -> Loc.tr("sending")
        is HelpState.Sent ->
            status?.let { Loc.tr("family_told_value", Loc.l(it)) } ?: Loc.tr("family_notified")
        HelpState.Failed -> Loc.tr("could_not_send")
    }

    fun helpHint(s: HelpState): String = when (s) {
        HelpState.Idle -> Loc.tr("double_tap_to_tell_your")
        HelpState.Failed -> Loc.tr("call_directly_or_double")
        else -> ""
    }

    /** Spoken when Help changes in place. Null = stay quiet. */
    fun helpAnnouncement(s: HelpState): String? = when (s) {
        HelpState.Sending -> Loc.tr("sending_your_request_for")
        is HelpState.Sent -> Loc.tr("your_family_has_been")
        HelpState.Failed -> Loc.tr("could_not_send_please")
        HelpState.Idle -> null
    }
}
