package com.freiolabs.knowme.wear.ui

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.wear.compose.material3.MaterialTheme
import androidx.wear.compose.material3.Text
import com.freiolabs.knowme.wear.AppModel
import com.freiolabs.knowme.wear.generated.Brand
import com.freiolabs.knowme.wear.generated.Copy

@Composable
fun TodayScreen(model: AppModel, onInIt: () -> Unit, onLog: () -> Unit, onSupport: () -> Unit, onLink: () -> Unit) {
    val screen = model.screen
    Page {
        for (habit in screen.habits) {
            Column(
                modifier = Modifier.semantics(mergeDescendants = true) {},
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Text(
                    "${habit.daysSince}",
                    color = Brand.text,
                    textAlign = TextAlign.Center,
                    style = MaterialTheme.typography.displayMedium,
                )
                // One habit needs no name, and a wrist is easy to read from the next seat.
                Quiet(
                    (if (habit.daysSince == 1) Copy.daySince else Copy.daysSince) +
                        if (screen.habits.size > 1) " · ${habit.label}" else "",
                )
            }
        }
        PrimaryButton(Copy.imInIt, Modifier.padding(top = spaceSm), onClick = onInIt)
        QuietButton(Copy.logMoment, onClick = onLog)
        Quiet(
            if (screen.today.isEmpty()) Copy.todayEmpty
            else "${screen.today.size} ${if (screen.today.size == 1) Copy.momentToday else Copy.momentsToday}",
        )
        Quiet(Copy.moreOnPhone)
        if (model.phoneHasApp || model.linked) {
            QuietButton(if (model.linked) Copy.linked else Copy.linkOffer, onClick = onLink)
        }
        QuietButton(Copy.supportTitle, onClick = onSupport)
    }
}
