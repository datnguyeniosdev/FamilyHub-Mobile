package vn.familyhug.nativeapp.features.checkin

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

sealed interface HelpState {
    data object Idle : HelpState
    data object Sending : HelpState
    data class Sent(val atMillis: Long) : HelpState
    data object Failed : HelpState
}

data class SosRequest(val id: String, val createdAtMillis: Long)

interface SosApi {
    /** Sends the help request. Idempotent; the caller may retry the same request. */
    suspend fun send(): SosRequest
}

/**
 * Help (SOS): one tap, in place. Never queued and never replayed later: offline or failed says to call
 * directly (rules R2). Once sent it stays sent. Port of iOS `HelpModel`.
 *
 * Without a [SosApi] the request is never faked — except in the demo mode the iOS app uses
 * (`-fhDemo`), so the screen can be exercised without a server.
 */
class HelpViewModel(
    private val sos: SosApi? = null,
    private val demo: Boolean = false,
    private val latencyMs: Long = 600,
) : ViewModel() {
    private val _state = MutableStateFlow<HelpState>(HelpState.Idle)
    val state: StateFlow<HelpState> = _state.asStateFlow()

    /** Debug/demo hook (tests): the next send fails as if the network were down. */
    @Volatile var offline = false

    fun send() = viewModelScope.launch {
        val cur = _state.value
        if (cur != HelpState.Idle && cur != HelpState.Failed) return@launch // single flight, once sent stays sent
        _state.value = HelpState.Sending
        val api = sos
        if (api == null) {
            if (!demo) {
                _state.value = HelpState.Failed // no server client: never "sent"
                return@launch
            }
            delay(latencyMs)
            _state.value = if (offline) HelpState.Failed else HelpState.Sent(System.currentTimeMillis())
            return@launch
        }
        _state.value = try {
            val r = api.send()
            HelpState.Sent(r.createdAtMillis)
        } catch (e: Exception) {
            HelpState.Failed // never queued or replayed: a failure says call directly
        }
    }
}
