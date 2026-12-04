package com.freiolabs.knowme.wear.ui

import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.util.lerp
import androidx.wear.compose.foundation.LocalReduceMotion
import androidx.wear.compose.material3.MaterialTheme
import androidx.wear.compose.material3.ScreenScaffold
import androidx.wear.compose.material3.Text
import com.freiolabs.knowme.wear.AppModel
import com.freiolabs.knowme.wear.core.ScreenHabit
import com.freiolabs.knowme.wear.generated.Brand
import com.freiolabs.knowme.wear.generated.Copy
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.time.Duration
import java.time.Instant

private enum class Part { Words, Breath, Check }

/** The urge screen: your reasons, what has helped, a slow breath on the wrist, then one question. */
@Composable
fun InItScreen(model: AppModel, left: () -> Boolean, onDone: () -> Unit) {
    val habits = model.screen.habits
    val context = LocalContext.current
    val session = model.session
    val habit = session?.let { s -> habits.firstOrNull { it.id == s.habitId } }
    var part by rememberSaveable { mutableStateOf<Part?>(null) }
    var intensity by rememberSaveable { mutableIntStateOf(AppModel.START_INTENSITY) }

    LaunchedEffect(Unit) {
        if (model.session == null && habits.size == 1) model.startSession(habits[0].id)
    }
    DisposableEffect(Unit) {
        onDispose { if (left()) model.endSession() }
    }

    if (session == null || habit == null) {
        Page(Copy.logHabit) {
            for (option in habits) Chip(option.label) { model.startSession(option.id) }
        }
        return
    }

    // Against the clock, so time with the wrist down still counts.
    LaunchedEffect(session.endsAt) {
        delay(Duration.between(Instant.now(), session.endsAt).toMillis().coerceAtLeast(0))
        part = Part.Check
    }

    val hasWords = habit.reasons.isNotEmpty() || habit.topHelpers.isNotEmpty()
    Crossfade(part ?: if (hasWords) Part.Words else Part.Breath, animationSpec = tween(Brand.baseMs), label = "in it") { shown ->
        when (shown) {
            Part.Words -> WordsPage(habit) { part = Part.Breath }
            Part.Breath -> BreathPage(session.endsAt) { part = Part.Check }
            Part.Check -> IntensityPage(Copy.whereNow, intensity, { intensity = it }, Copy.save) {
                // Same record as the phone's I'm in it.
                model.logMoment(habitId = habit.id, intensity = intensity, outcome = "rode_it_out")
                tapWrist(context, WristTap.Saved)
                onDone()
            }
        }
    }
}

/** Your own words first. Next moves on to the breath. */
@Composable
private fun WordsPage(habit: ScreenHabit, onNext: () -> Unit) {
    var shown by remember { mutableIntStateOf(0) }
    // One at a time, slowly.
    LaunchedEffect(habit.reasons) {
        for (index in habit.reasons.indices) {
            delay(Brand.slowMs.toLong())
            shown = index + 1
        }
    }
    Page {
        if (habit.reasons.isNotEmpty()) {
            Quiet(Copy.yourReasons)
            habit.reasons.forEachIndexed { index, reason ->
                val alpha by animateFloatAsState(if (index < shown) 1f else 0f, tween(Brand.slowMs), label = "reason")
                Body(reason, Modifier.alpha(alpha))
            }
        }
        if (habit.topHelpers.isNotEmpty()) {
            Quiet(Copy.whatHelps, Modifier.padding(top = spaceSm))
            Body(habit.topHelpers.joinToString(" · "))
        }
        PrimaryButton(Copy.next, Modifier.padding(top = spaceSm), onClick = onNext)
    }
}

/** 4 seconds in, 6 seconds out, with a tap on the wrist at each turn. Still when the watch is set to reduce motion. */
@Composable
private fun BreathPage(endsAt: Instant, onThrough: () -> Unit) {
    val context = LocalContext.current
    val view = LocalView.current
    val reduceMotion = LocalReduceMotion.current
    // 0 is breathed out, 1 is breathed in.
    val breath = remember { Animatable(0f) }
    var inhaling by remember { mutableStateOf(false) }
    val left by remainingText(endsAt)

    LaunchedEffect(Unit) {
        // The clock paces the breath, not the animation: a watch with animations off still breathes 4 and 6.
        while (true) {
            inhaling = true
            tapWrist(context, WristTap.BreatheIn)
            launch { breath.animateTo(1f, tween(Brand.breathInMs, easing = FastOutSlowInEasing)) }
            delay(Brand.breathInMs.toLong())
            inhaling = false
            tapWrist(context, WristTap.BreatheOut)
            launch { breath.animateTo(0f, tween(Brand.breathOutMs, easing = FastOutSlowInEasing)) }
            delay(Brand.breathOutMs.toLong())
        }
    }
    // The screen stays on for the breath, and goes back to its usual timeout after it.
    DisposableEffect(view) {
        view.keepScreenOn = true
        onDispose { view.keepScreenOn = false }
    }

    ScreenScaffold {
        Box(Modifier.fillMaxSize()) {
            Canvas(Modifier.fillMaxSize()) {
                // A layer at scale 1 fills the screen's width. The faint outer layers spill past it.
                val base = size.minDimension / 2
                for (layer in Brand.breathLayers) {
                    drawCircle(
                        color = Brand.accent,
                        radius = base * if (reduceMotion) layer.scaleOut else lerp(layer.scaleOut, layer.scaleIn, breath.value),
                        alpha = lerp(layer.opacityOut, layer.opacityIn, breath.value),
                    )
                }
            }
            Column(Modifier.fillMaxSize(), horizontalAlignment = Alignment.CenterHorizontally) {
                // The word sits in the middle of the room above the button, whatever the text size.
                Column(
                    modifier = Modifier.weight(1f).semantics(mergeDescendants = true) {},
                    verticalArrangement = Arrangement.Center,
                    horizontalAlignment = Alignment.CenterHorizontally,
                ) {
                    Text(if (inhaling) Copy.breatheIn else Copy.breatheOut, color = Brand.text, style = MaterialTheme.typography.bodyLarge)
                    Text(left, color = Brand.muted, style = MaterialTheme.typography.bodySmall)
                }
                PrimaryButton(
                    Copy.through,
                    Modifier.padding(horizontal = spaceLg + spaceMd).padding(bottom = spaceSm),
                    onClick = onThrough,
                )
            }
        }
    }
}

/** Minutes and seconds to the end of the session, ticking once a second. */
@Composable
private fun remainingText(endsAt: Instant): androidx.compose.runtime.State<String> {
    val end by rememberUpdatedState(endsAt)
    val text = remember { mutableStateOf(clock(endsAt)) }
    LaunchedEffect(Unit) {
        while (true) {
            text.value = clock(end)
            delay(1000)
        }
    }
    return text
}

private fun clock(endsAt: Instant): String {
    val seconds = Duration.between(Instant.now(), endsAt).seconds.coerceAtLeast(0)
    return "%d:%02d".format(seconds / 60, seconds % 60)
}
