package com.freiolabs.knowme.wear.ui

import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.tween
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.wear.compose.material3.MaterialTheme
import androidx.wear.compose.material3.Text
import com.freiolabs.knowme.wear.AppModel
import com.freiolabs.knowme.wear.core.ScreenHabit
import com.freiolabs.knowme.wear.generated.Brand
import com.freiolabs.knowme.wear.generated.Copy
import kotlinx.coroutines.delay

private enum class Step { Habit, Intensity, Context, Feelings, Outcome, Helpers, Noted }

/** One question per page. A swipe back leaves without saving. */
@Composable
fun LogScreen(model: AppModel, onDone: () -> Unit) {
    val screen = model.screen
    val context = LocalContext.current
    var step by rememberSaveable { mutableStateOf(if (screen.habits.size > 1) Step.Habit else Step.Intensity) }
    var habitId by rememberSaveable { mutableStateOf<String?>(null) }
    var intensity by rememberSaveable { mutableIntStateOf(AppModel.START_INTENSITY) }
    var where by rememberSaveable { mutableStateOf("home") }
    var feelings by rememberSaveable { mutableStateOf(listOf<String>()) }
    var helpers by rememberSaveable { mutableStateOf(listOf<String>()) }
    val habit: ScreenHabit? = screen.habits.firstOrNull { it.id == habitId } ?: screen.habits.firstOrNull()

    fun save(outcome: String) {
        if (habit == null) return
        model.logMoment(
            habitId = habit.id, intensity = intensity, context = where,
            feelings = screen.feelingTags.filter { it in feelings }, outcome = outcome,
            helpers = if (outcome == "rode_it_out") screen.helperTags.filter { it in helpers } else emptyList(),
        )
        tapWrist(context, WristTap.Saved)
        step = Step.Noted
    }

    Crossfade(step, animationSpec = tween(Brand.baseMs), label = "log step") { shown ->
        when (shown) {
            Step.Habit -> Page(Copy.logHabit) {
                for (option in screen.habits) {
                    Chip(option.label) {
                        habitId = option.id
                        step = Step.Intensity
                    }
                }
            }
            Step.Intensity -> IntensityPage(Copy.logIntensity, intensity, { intensity = it }, Copy.next) { step = Step.Context }
            Step.Context -> Page(Copy.logContext) {
                for (option in Copy.contexts) {
                    Chip(option) {
                        where = option
                        step = Step.Feelings
                    }
                }
            }
            Step.Feelings -> Page(Copy.logFeelings) {
                for (tag in screen.feelingTags) {
                    ToggleChip(tag, tag in feelings) { feelings = if (tag in feelings) feelings - tag else feelings + tag }
                }
                PrimaryButton(if (feelings.isEmpty()) Copy.skip else Copy.next, Modifier.padding(top = spaceSm)) { step = Step.Outcome }
            }
            Step.Outcome -> Page(habit?.question) {
                // Yes and No look the same: an answer is an observation, not a verdict.
                Row(Modifier.fillMaxWidth().padding(top = spaceSm), horizontalArrangement = Arrangement.spacedBy(spaceSm)) {
                    Chip(Copy.yes, Modifier.weight(1f)) { save("used") }
                    Chip(Copy.no, Modifier.weight(1f)) { step = Step.Helpers }
                }
            }
            Step.Helpers -> Page(Copy.logHelpers) {
                for (tag in screen.helperTags) {
                    ToggleChip(tag, tag in helpers) { helpers = if (tag in helpers) helpers - tag else helpers + tag }
                }
                PrimaryButton(Copy.save, Modifier.padding(top = spaceSm)) { save("rode_it_out") }
            }
            Step.Noted -> {
                Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                    Text(Copy.noted, color = Brand.text, style = MaterialTheme.typography.titleMedium)
                }
                LaunchedEffect(Unit) {
                    delay(NOTED_MS)
                    onDone()
                }
            }
        }
    }
}

/** Long enough to read one word. */
private const val NOTED_MS = 1000L
