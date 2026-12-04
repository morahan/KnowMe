package com.freiolabs.knowme.wear

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import com.freiolabs.knowme.wear.core.WatchStore
import com.freiolabs.knowme.wear.link.DataLayerPhoneLink
import com.freiolabs.knowme.wear.ui.App
import java.io.File

class MainActivity : ComponentActivity() {
    private val model by lazy {
        AppModel(
            WatchStore(File(filesDir, "knowme-watch.json")),
            getSharedPreferences("knowme", MODE_PRIVATE),
            DataLayerPhoneLink(applicationContext),
        )
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent { App(model) }
    }

    override fun onStart() {
        super.onStart()
        // Coming back may be a new day.
        model.refresh()
    }

    override fun onStop() {
        super.onStop()
        // Leaving is a second chance to write.
        model.persist()
    }
}
