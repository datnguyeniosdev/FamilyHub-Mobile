package vn.familyhug.nativeapp

import java.io.IOException
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import vn.familyhug.nativeapp.a11y.HomeA11y
import vn.familyhug.nativeapp.core.Loc
import vn.familyhug.nativeapp.features.checkin.HelpState
import vn.familyhug.nativeapp.features.checkin.HelpViewModel
import vn.familyhug.nativeapp.features.checkin.SosApi
import vn.familyhug.nativeapp.features.checkin.SosRequest

/** Guards for the SOS rule (docs/rules.md R2): one tap, in place, never queued, never replayed. */
class HelpViewModelTest {
    @get:Rule val main = MainDispatcherRule()

    private class FakeSos(var error: Exception? = null, private val latencyMs: Long = 0) : SosApi {
        var calls = 0
        override suspend fun send(): SosRequest {
            calls++
            delay(latencyMs)
            error?.let { throw it }
            return SosRequest("sos-1", 12345L)
        }
    }

    @Test
    fun `without a server client help is never sent`() = runTest {
        val vm = HelpViewModel(sos = null)
        vm.send()
        assertTrue(vm.state.value is HelpState.Failed)
    }

    @Test
    fun `server accepted help shows sent with the server time`() = runTest {
        val vm = HelpViewModel(sos = FakeSos())
        vm.send()
        val s = vm.state.value
        assertTrue(s is HelpState.Sent)
        assertEquals(12345L, (s as HelpState.Sent).atMillis)
    }

    @Test
    fun `failed help says call directly and is never queued`() = runTest {
        val vm = HelpViewModel(sos = FakeSos(error = IOException()))
        vm.send()
        assertTrue(vm.state.value is HelpState.Failed)
        assertEquals(Loc.tr("could_not_send"), HomeA11y.helpValue(HelpState.Failed, null))
    }

    @Test
    fun `repeat taps while sending are ignored - single flight`() = runTest {
        val api = FakeSos(latencyMs = 1000)
        val vm = HelpViewModel(sos = api)
        launch { vm.send() }
        runCurrent() // now sending
        vm.send() // ignored
        advanceUntilIdle()
        assertEquals(1, api.calls)
        assertTrue(vm.state.value is HelpState.Sent)
    }

    @Test
    fun `once sent it stays sent`() = runTest {
        val api = FakeSos()
        val vm = HelpViewModel(sos = api)
        vm.send()
        vm.send() // must not send again
        assertEquals(1, api.calls)
        assertTrue(vm.state.value is HelpState.Sent)
    }

    @Test
    fun `demo mode fakes a send like the iOS -fhDemo hook`() = runTest {
        val vm = HelpViewModel(demo = true, latencyMs = 0)
        vm.send()
        assertTrue(vm.state.value is HelpState.Sent)
        val vm2 = HelpViewModel(demo = true, latencyMs = 0)
        vm2.offline = true
        vm2.send()
        assertTrue(vm2.state.value is HelpState.Failed) // demo offline still says the truth
    }
}
