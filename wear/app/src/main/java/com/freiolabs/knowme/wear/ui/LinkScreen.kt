package com.freiolabs.knowme.wear.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.ui.Modifier
import com.freiolabs.knowme.wear.AppModel
import com.freiolabs.knowme.wear.generated.Copy

/** The one question before anything is shared with the phone. Swiping it away changes nothing. */
@Composable
fun LinkScreen(model: AppModel, left: () -> Boolean) {
    DisposableEffect(Unit) {
        onDispose { if (left()) model.closedLinkQuestion() }
    }
    Page(Copy.linkTitle) {
        Quiet(Copy.linkBody)
        // The same size, side by side: neither answer is the favored one.
        Row(Modifier.fillMaxWidth().padding(top = spaceSm), horizontalArrangement = Arrangement.spacedBy(spaceSm)) {
            ToggleChip(Copy.link, model.linked, Modifier.weight(1f)) { model.link() }
            Chip(Copy.notNow, Modifier.weight(1f)) { model.notNow() }
        }
    }
}
