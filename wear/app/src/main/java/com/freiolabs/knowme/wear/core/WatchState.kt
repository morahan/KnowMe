package com.freiolabs.knowme.wear.core

import kotlinx.serialization.Serializable

/** Everything the watch keeps. Mirrors `WatchState` in src/lib/watch/reference.ts. */
@Serializable
data class WatchState(
    val watchId: String,
    val linked: Boolean = false,
    val nextSeq: Int = 1,
    /** Presets picked on the watch. Kept for good: they name habits in changes the phone has not confirmed. */
    val localHabits: List<LocalHabit> = emptyList(),
    val outbox: List<WatchChange> = emptyList(),
    /** The last PhoneDoc applied. Null until the first one arrives. */
    val phone: PhoneDoc? = null,
    /** The phone install this watch agreed to share with. Null from each Link tap until that phone first answers. */
    val linkedPhoneId: String? = null,
) {
    fun pickHabits(habits: List<LocalHabit>): WatchState {
        val fresh = habits.filter { h -> localHabits.none { it.habitKind == h.habitKind } }.distinctBy { it.habitKind }
        return copy(
            nextSeq = nextSeq + fresh.size,
            localHabits = localHabits + fresh,
            outbox = outbox + fresh.mapIndexed { i, h -> HabitChange(nextSeq + i, h.id, h.habitKind, h.created_at) },
        )
    }

    fun logMoment(m: WatchMoment): WatchState = copy(
        nextSeq = nextSeq + 1,
        outbox = outbox + MomentChange(nextSeq, m.id, m.habit_id, m.created_at, m.intensity, m.context, m.feelings, m.outcome, m.helpers),
    )

    /** Each Link is a fresh yes: whichever phone answers next is the one agreed to. */
    fun link(): WatchState = copy(linked = true, linkedPhoneId = null)

    fun notNow(): WatchState = copy(linked = false)

    /** Takes the phone's copy. Only a linked watch does; a new phone install asks again. */
    fun apply(doc: PhoneDoc): WatchState {
        if (!linked) return this
        if (linkedPhoneId != null && linkedPhoneId != doc.phoneId) return copy(linked = false)
        val acked = doc.ack?.takeIf { it.watchId == watchId }?.seq ?: 0
        return copy(phone = doc, linkedPhoneId = doc.phoneId, outbox = outbox.filter { it.seq > acked })
    }

    /** What the watch publishes. Nothing but its id leaves the watch before Link. */
    val watchDoc: WatchDoc
        get() = WatchDoc(watchId = watchId, linked = linked, outbox = if (linked) outbox.take(MAX_OUTBOX_PER_DOC) else emptyList())
}
