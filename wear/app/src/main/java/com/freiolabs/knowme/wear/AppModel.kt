package com.freiolabs.knowme.wear

import android.content.SharedPreferences
import android.util.Log
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.freiolabs.knowme.wear.core.LocalHabit
import com.freiolabs.knowme.wear.core.PhoneDoc
import com.freiolabs.knowme.wear.core.ScreenData
import com.freiolabs.knowme.wear.core.ScreenDefaults
import com.freiolabs.knowme.wear.core.Timestamp
import com.freiolabs.knowme.wear.core.WatchMoment
import com.freiolabs.knowme.wear.core.WatchState
import com.freiolabs.knowme.wear.core.WatchStore
import com.freiolabs.knowme.wear.core.screenData
import com.freiolabs.knowme.wear.generated.Copy
import com.freiolabs.knowme.wear.link.PhoneLink
import java.time.Instant
import java.util.UUID

/** An I'm in it session in progress. Kept by its end time so the clock is right after the app is reopened. */
data class InItSession(val habitId: String, val endsAt: Instant)

class AppModel(
    private val store: WatchStore,
    private val prefs: SharedPreferences,
    /** Null where there is no way to reach a phone. The app is whole without it. */
    private val phone: PhoneLink? = null,
    private val now: () -> Instant = Instant::now,
) {
    private var state: WatchState = store.load()
    private var unsaved = false

    var screen: ScreenData by mutableStateOf(screenData(state, now(), DEFAULTS))
        private set
    var session: InItSession? by mutableStateOf(savedSession())
        private set

    /** The person tapped Link, and has not tapped Not now since. */
    var linked: Boolean by mutableStateOf(state.linked)
        private set

    /** KnowMe is on the paired phone, so linking is possible. */
    var phoneHasApp: Boolean by mutableStateOf(false)
        private set

    /** The Link question is on screen. */
    var askingToLink: Boolean by mutableStateOf(false)
        private set

    init {
        phone?.onPhoneApp = ::phoneApp
        phone?.onPhoneDoc = ::receive
        phone?.start()
    }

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
        val wasLinked = state.linked
        state = body(state)
        unsaved = true
        persist()
        refresh()
        linked = state.linked
        // Nothing is sent before Link. After Not now, one last document tells the phone to stop.
        if (state.linked || wasLinked) phone?.publish(state.watchDoc)
    }

    // The link

    private var asked: Boolean
        get() = prefs.getBoolean(LINK_ASKED, false)
        set(value) = prefs.edit().putBoolean(LINK_ASKED, value).apply()

    private fun phoneApp(installed: Boolean) {
        phoneHasApp = installed
        // Ask once. After that the row on Today is the way back.
        if (installed && !state.linked && !asked) askingToLink = true
        if (state.linked) phone?.publish(state.watchDoc)
    }

    private fun receive(doc: PhoneDoc) {
        if (!state.linked || doc == state.phone) return
        change { it.apply(doc) }
        // A different phone install: the old yes does not cover it. Ask again, and keep asking
        // on later launches until the person answers.
        if (!state.linked) {
            asked = false
            askingToLink = true
        }
    }

    /** The row on Today: the way back to the question. */
    fun askToLink() {
        askingToLink = true
    }

    fun link() {
        asked = true
        askingToLink = false
        change { it.link() }
        phone?.latest?.let(::receive)
    }

    fun notNow() {
        asked = true
        askingToLink = false
        if (state.linked) change { it.notNow() }
    }

    /** The Link question was closed without an answer. Nothing changes. */
    fun closedLinkQuestion() {
        asked = true
        askingToLink = false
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
        private const val LINK_ASKED = "linkAsked"
        private val DEFAULTS = ScreenDefaults(Copy.presetLabels, Copy.presetQuestions, Copy.feelingTags, Copy.helperTags)

        private fun newId() = UUID.randomUUID().toString()
    }
}
