package vn.familyhug.nativeapp

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

sealed interface HeroState {
    data object Pending : HeroState
    data object Submitting : HeroState
    data class Confirmed(val atMillis: Long) : HeroState
    data class AlreadyConfirmed(val atMillis: Long) : HeroState
    data object Queued : HeroState
    data object Failed : HeroState
    data class NotDue(val at: String?) : HeroState
    data object Expired : HeroState
}

data class CheckInUi(val occurrence: Occurrence? = null, val state: HeroState = HeroState.Pending, val loadFailed: Boolean = false)

/** One check-in. A tap sends once; success is shown only after the server accepted. Survives rotation and folding. */
class CheckInViewModel(private val id: String, private val repo: CheckInRepository) : ViewModel() {
    private val _ui = MutableStateFlow(CheckInUi())
    val ui: StateFlow<CheckInUi> = _ui.asStateFlow()

    fun load() = viewModelScope.launch { loadNow() }

    suspend fun loadNow() {
        try {
            val o = repo.fetch(id)
            val s = when (o.status) {
                OccurrenceStatus.Confirmed -> HeroState.AlreadyConfirmed(o.confirmedAtMillis ?: 0)
                OccurrenceStatus.Expired, OccurrenceStatus.Cancelled -> HeroState.Expired
                OccurrenceStatus.NotDue -> HeroState.NotDue(o.dueLabel)
                OccurrenceStatus.Pending -> HeroState.Pending
            }
            _ui.value = CheckInUi(o, s)
        } catch (e: Exception) {
            _ui.value = _ui.value.copy(loadFailed = true)
        }
    }

    fun confirm() = viewModelScope.launch { confirmNow() }

    suspend fun confirmNow() {
        val cur = _ui.value.state
        if (cur != HeroState.Pending && cur != HeroState.Failed && cur != HeroState.Queued) return // single flight
        _ui.value = _ui.value.copy(state = HeroState.Submitting)
        _ui.value = _ui.value.copy(
            state = try {
                HeroState.Confirmed(repo.confirm(id))
            } catch (e: ExpiredException) {
                HeroState.Expired
            } catch (e: OfflineException) {
                HeroState.Queued // waiting, never drawn as success
            } catch (e: Exception) {
                HeroState.Failed
            },
        )
    }
}
