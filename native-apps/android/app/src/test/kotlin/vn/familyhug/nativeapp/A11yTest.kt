package vn.familyhug.nativeapp

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test
import vn.familyhug.nativeapp.a11y.CheckInA11y
import vn.familyhug.nativeapp.a11y.HomeA11y
import vn.familyhug.nativeapp.core.Loc
import vn.familyhug.nativeapp.features.checkin.HeroState
import vn.familyhug.nativeapp.features.checkin.HelpState

/** Spoken text for the hero and Help buttons must exist and be honest (rules R4; iOS unit-tests the same). */
class CheckInA11yTest {
    @Test
    fun `value speaks the state, empty while waiting for a tap`() {
        assertEquals("", CheckInA11y.value(HeroState.Pending))
        assertEquals(Loc.tr("sending"), CheckInA11y.value(HeroState.Submitting))
        assertEquals(Loc.tr("reported"), CheckInA11y.value(HeroState.Confirmed(100L)))
        assertEquals(Loc.tr("reported"), CheckInA11y.value(HeroState.AlreadyConfirmed(100L)))
        assertEquals(Loc.tr("not_sent_will_be"), CheckInA11y.value(HeroState.Queued))
        assertEquals(Loc.tr("could_not_send"), CheckInA11y.value(HeroState.Failed))
        assertEquals(Loc.tr("not_time_yet_opens", "13:00"), CheckInA11y.value(HeroState.NotDue("13:00")))
        assertEquals(Loc.tr("status_overdue"), CheckInA11y.value(HeroState.Expired))
    }

    @Test
    fun `hint only when a tap can still do something`() {
        assertEquals(Loc.tr("double_tap_to_tell"), CheckInA11y.hint(HeroState.Pending))
        assertEquals(Loc.tr("double_tap_to_send"), CheckInA11y.hint(HeroState.Queued))
        assertEquals(Loc.tr("double_tap_to_try"), CheckInA11y.hint(HeroState.Failed))
        assertEquals("", CheckInA11y.hint(HeroState.Confirmed(100L)))
        assertEquals("", CheckInA11y.hint(HeroState.Submitting))
    }

    @Test
    fun `announcement only for states a send can finish in`() {
        assertNull(CheckInA11y.announcement(HeroState.Pending))
        assertNull(CheckInA11y.announcement(HeroState.Submitting))
        assertNull(CheckInA11y.announcement(HeroState.AlreadyConfirmed(100L)))
        assertNotNull(CheckInA11y.announcement(HeroState.Confirmed(100L)))
        assertNotNull(CheckInA11y.announcement(HeroState.Queued))
        assertNotNull(CheckInA11y.announcement(HeroState.Failed))
    }
}

class HomeA11yTest {
    @Test
    fun `help value is honest about the state`() {
        assertEquals("", HomeA11y.helpValue(HelpState.Idle, null))
        assertEquals(Loc.tr("sending"), HomeA11y.helpValue(HelpState.Sending, null))
        assertEquals(Loc.tr("family_notified"), HomeA11y.helpValue(HelpState.Sent(1L), null))
        assertEquals(Loc.tr("family_told_value", "đã nhận"), HomeA11y.helpValue(HelpState.Sent(1L), "đã nhận"))
        assertEquals(Loc.tr("could_not_send"), HomeA11y.helpValue(HelpState.Failed, null))
    }

    @Test
    fun `help hint only while idle or failed`() {
        assertEquals(Loc.tr("double_tap_to_tell_your"), HomeA11y.helpHint(HelpState.Idle))
        assertEquals(Loc.tr("call_directly_or_double"), HomeA11y.helpHint(HelpState.Failed))
        assertEquals("", HomeA11y.helpHint(HelpState.Sending))
        assertEquals("", HomeA11y.helpHint(HelpState.Sent(1L)))
    }

    @Test
    fun `RULE in-place - every help change is spoken in place, never a success word before the server`() {
        assertEquals(Loc.tr("sending_your_request_for"), HomeA11y.helpAnnouncement(HelpState.Sending))
        assertEquals(Loc.tr("your_family_has_been"), HomeA11y.helpAnnouncement(HelpState.Sent(1L)))
        assertEquals(Loc.tr("could_not_send_please"), HomeA11y.helpAnnouncement(HelpState.Failed))
        assertNull(HomeA11y.helpAnnouncement(HelpState.Idle))
    }
}
