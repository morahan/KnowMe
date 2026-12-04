package com.freiolabs.knowme.wear

import android.content.SharedPreferences
import android.util.Log
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.freiolabs.knowme.wear.core.LocalHabit
import com.freiolabs.knowme.wear.core.ScreenData
import com.freiolabs.knowme.wear.core.ScreenDefaults
import com.freiolabs.knowme.wear.core.Timestamp
import com.freiolabs.knowme.wear.core.WatchMoment
import com.freiolabs.knowme.wear.core.WatchState
import com.freiolabs.knowme.wear.core.WatchStore
import com.freiolabs.knowme.wear.core.screenData
import com.freiolabs.knowme.wear.generated.Copy
import java.time.Instant
import java.util.UUID

/** An I'm in it session in progress. Kept by its end time so the clock is right after the app is reopened. */
data class InItSession(val habitId: String, val endsAt: Instant)

class AppModel(
    private val store: WatchStore,
    private val prefs: SharedPreferences,
    private val now: () -> Instant = Instant::now,
) {
    private var state: WatchState = store.load()
    private var unsaved = false

    var screen: ScreenData by mutableStateOf(screenData(state, now(), DEFAULTS))
        private set
    var session: InItSession? by mutableStateOf(savedSession())
        private set

    fun refresh() {
        screen = screenData(state, now(), DEFAULTS)
    }

    fun persist() {
        if (!unsaved) return
        runCatching { store.save(state) }
            .onSuccess { unsaved = false }
            .onFailure { Log.e("KnowMe", "KnowMe could not save: ${it.message}") }
    }

    private fun change(body: (WatchState) -> WatchState) {
        state = body(state)
        unsaved = true
        persist()
        refresh()
    }

    fun pickHabits(kinds: List<String>) {
        val created = Timestamp.string(now())
        change { it.pickHabits(kinds.map { kind -> LocalHabit(newId(), kind, created) }) }
    }

    fun logMoment(
        habitId: String,
        intensity: Int,
        context: String = "home",
        feelings: List<String> = emptyList(),
        outcome: String,
        helpers: List<String> = emptyList(),
    ) {
        val moment = WatchMoment(newId(), habitId, Timestamp.string(now()), intensity, context, feelings, outcome, helpers)
        change { it.logMoment(moment) }
    }

    fun startSession(habitId: String) {
        val started = InItSession(habitId, now().plusSeconds(SESSION_SECONDS))
        session = started
        prefs.edit().putString(SESSION_HABIT, started.habitId).putLong(SESSION_ENDS, started.endsAt.toEpochMilli()).apply()
    }

    fun endSession() {
        session = null
        prefs.edit().remove(SESSION_HABIT).remove(SESSION_ENDS).apply()
    }

    private fun savedSession(): InItSession? {
        val habitId = prefs.getString(SESSION_HABIT, null) ?: return null
        val endsAt = Instant.ofEpochMilli(prefs.getLong(SESSION_ENDS, 0))
        return if (endsAt.isAfter(now())) InItSession(habitId, endsAt) else null
    }

    companion object {
        /** The same 20 minutes as the phone (src/features/in-it/logic.ts). */
        const val SESSION_SECONDS = 20L * 60

        /** Where the crown starts. The phone starts empty; a crown needs a place to turn from. */
        const val START_INTENSITY = 5

        private const val SESSION_HABIT = "inItHabit"
        private const val SESSION_ENDS = "inItEndsAt"
        private val DEFAULTS = ScreenDefaults(Copy.presetLabels, Copy.presetQuestions, Copy.feelingTags, Copy.helperTags)

        private fun newId() = UUID.randomUUID().toString()
    }
}
