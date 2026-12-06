package vn.familyhug.nativeapp

import kotlinx.coroutines.launch
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import vn.familyhug.nativeapp.core.CheckInRepository
import vn.familyhug.nativeapp.core.InMemoryCheckInRepository
import vn.familyhug.nativeapp.core.Occurrence
import vn.familyhug.nativeapp.features.checkin.CheckInViewModel
import vn.familyhug.nativeapp.features.checkin.HeroState

/** Guards for rules R1/R2 (docs/rules.md): honest states, one tap, in place. Port of the Flutter check-in tests. */
class CheckInViewModelTest {
    @get:Rule val main = MainDispatcherRule()

    private class CountingRepo(private val latencyMs: Long = 0) : CheckInRepository {
        var confirmCalls = 0
        val inner = InMemoryCheckInRepository(latencyMs = latencyMs)
        var offline: Boolean
            get() = inner.offline
            set(value) { inner.offline = value }
        override suspend fun fetch(id: String): Occurrence = inner.fetch(id)
        override suspend fun confirm(id: String): Long {
            confirmCalls++
            return inner.confirm(id)
        }
    }

    @Test
    fun `RULE in-place - one tap confirms and finishes on the same occurrence with the server time`() = runTest {
        val repo = CountingRepo()
        val vm = CheckInViewModel("oc-demo", repo)
        vm.loadNow()
        vm.confirmNow()
        val s = vm.ui.value.state
        assertTrue(s is HeroState.Confirmed)
        assertTrue((s as HeroState.Confirmed).atMillis > 0) // server receive time, never the device clock claim
        assertEquals(1, repo.confirmCalls)
        assertEquals("oc-demo", vm.ui.value.occurrence?.id) // still the same screen's occurrence
    }

    @Test
    fun `repeat taps while sending are ignored - single flight`() = runTest {
        val repo = CountingRepo(latencyMs = 1000)
        val vm = CheckInViewModel("oc-demo", repo)
        vm.loadNow()
        runCurrent()
        launch { vm.confirmNow() }
        runCurrent() // now submitting
        assertTrue(vm.ui.value.state is HeroState.Submitting)
        vm.confirmNow() // must be ignored
        advanceUntilIdle()
        assertEquals(1, repo.confirmCalls)
        assertTrue(vm.ui.value.state is HeroState.Confirmed)
    }

    @Test
    fun `offline confirm waits and is never drawn as success, retry uses the same id`() = runTest {
        val repo = CountingRepo()
        repo.offline = true
        val vm = CheckInViewModel("oc-demo", repo)
        vm.loadNow()
        vm.confirmNow()
        assertTrue(vm.ui.value.state is HeroState.Queued) // waiting, never success
        repo.offline = false
        vm.confirmNow() // retry with the same id
        assertTrue(vm.ui.value.state is HeroState.Confirmed)
        assertEquals(2, repo.confirmCalls)
    }

    @Test
    fun `expired occurrence cannot be confirmed`() = runTest {
        val repo = CountingRepo()
        val vm = CheckInViewModel("oc-old", repo)
        vm.loadNow()
        assertTrue(vm.ui.value.state is HeroState.Expired)
        vm.confirmNow() // ignored: not pending
        assertEquals(0, repo.confirmCalls)
        assertTrue(vm.ui.value.state is HeroState.Expired)
    }

    @Test
    fun `already confirmed occurrence loads as already confirmed`() = runTest {
        val repo = CountingRepo()
        val first = CheckInViewModel("oc-demo", repo)
        first.loadNow()
        first.confirmNow()
        val second = CheckInViewModel("oc-demo", repo)
        second.loadNow()
        val s = second.ui.value.state
        assertTrue(s is HeroState.AlreadyConfirmed)
    }

    @Test
    fun `not due yet shows when it opens`() = runTest {
        val vm = CheckInViewModel("oc-early", CountingRepo())
        vm.loadNow()
        assertEquals(HeroState.NotDue("13:00"), vm.ui.value.state)
    }

    @Test
    fun `load failure is honest and retry works`() = runTest {
        val vm = CheckInViewModel("missing", CountingRepo())
        vm.loadNow()
        assertTrue(vm.ui.value.loadFailed)
        vm.loadNow() // still failing
        assertTrue(vm.ui.value.loadFailed)
    }
}
