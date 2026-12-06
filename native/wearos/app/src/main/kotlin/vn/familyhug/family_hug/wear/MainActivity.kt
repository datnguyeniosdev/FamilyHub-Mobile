package vn.familyhug.family_hug.wear

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.runtime.mutableStateOf
import androidx.wear.ambient.AmbientLifecycleObserver

class MainActivity : ComponentActivity() {
    private val ambient = mutableStateOf(false)

    private val ambientCallback = object : AmbientLifecycleObserver.AmbientLifecycleCallback {
        override fun onEnterAmbient(ambientDetails: AmbientLifecycleObserver.AmbientDetails) { ambient.value = true }
        override fun onExitAmbient() { ambient.value = false }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        PhoneLink.init(applicationContext)
        lifecycle.addObserver(AmbientLifecycleObserver(this, ambientCallback))
        setContent { FamilyHugApp(ambient = ambient.value) }
    }

    override fun onStart() {
        super.onStart()
        PhoneLink.refresh() // ask the phone to publish a fresh state
    }
}
