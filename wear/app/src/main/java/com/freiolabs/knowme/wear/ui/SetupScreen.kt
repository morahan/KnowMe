package com.freiolabs.knowme.wear.ui

import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.freiolabs.knowme.wear.AppModel
import com.freiolabs.knowme.wear.generated.Copy

/** First run: pick what to look at. Own words and reasons are written on the phone. */
@Composable
fun SetupScreen(model: AppModel, onSupport: () -> Unit) {
    var picked by rememberSaveable { mutableStateOf(listOf<String>()) }
    Page(Copy.setupTitle) {
        Quiet(Copy.setupBody)
        for (kind in Copy.presetKinds) {
            ToggleChip(Copy.presetLabels[kind] ?: kind, kind in picked) {
                picked = if (kind in picked) picked - kind else picked + kind
            }
        }
        PrimaryButton(Copy.done, Modifier.padding(top = spaceSm), enabled = picked.isNotEmpty()) {
            model.pickHabits(Copy.presetKinds.filter { it in picked })
        }
        Quiet(Copy.setupMore)
        QuietButton(Copy.supportTitle, onClick = onSupport)
    }
}
