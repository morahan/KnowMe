package com.freiolabs.knowme.wear.core

import kotlinx.serialization.Serializable
import java.time.Instant
import java.time.ZoneId
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit

@Serializable
data class ScreenHabit(
    val id: String,
    val label: String,
    val question: String,
    val daysSince: Int,
    val topHelpers: List<String>,
    val reasons: List<String>,
)

@Serializable
data class ScreenMoment(val id: String, val habitId: String, val created_at: String, val intensity: Int)

class ScreenDefaults(
    val presetLabels: Map<String, String>,
    val presetQuestions: Map<String, String>,
    val feelingTags: List<String>,
    val helperTags: List<String>,
)

/** What the screens show, derived from the state. Mirrors `view` in src/lib/watch/reference.ts. */
@Serializable
data class ScreenData(
    val habits: List<ScreenHabit>,
    val today: List<ScreenMoment>,
    val feelingTags: List<String>,
    val helperTags: List<String>,
)

/** Timestamps in the exact form the phone writes (`Date.toISOString()` in JavaScript), so the two sort together as text. */
object Timestamp {
    private val format = DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'").withZone(ZoneOffset.UTC)

    fun string(instant: Instant): String = format.format(instant)

    fun instant(iso: String): Instant? = runCatching { Instant.parse(iso) }.getOrNull()
}

fun screenData(state: WatchState, now: Instant, defaults: ScreenDefaults, zone: ZoneId = ZoneId.systemDefault()): ScreenData {
    val today = now.atZone(zone).toLocalDate()
    fun dayOf(iso: String) = Timestamp.instant(iso)?.atZone(zone)?.toLocalDate()
    fun daysBetween(fromIso: String): Int = dayOf(fromIso)?.let { maxOf(0L, ChronoUnit.DAYS.between(it, today)).toInt() } ?: 0

    val phoneHabits = state.phone?.habits.orEmpty()
    val pendingHabitIds = state.outbox.filterIsInstance<HabitChange>().map { it.id }.toSet()
    // Before the first PhoneDoc every local habit shows. After it, only those the phone has not confirmed and does not already track.
    val localOnly = state.localHabits.filter { local ->
        (state.phone == null || local.id in pendingHabitIds) && phoneHabits.none { it.kind == local.habitKind }
    }

    /** The habit a moment belongs to, as shown: the phone's habit wins over a local one of the same kind. */
    fun resolve(habitId: String): String? {
        if (phoneHabits.any { it.id == habitId }) return habitId
        val local = state.localHabits.firstOrNull { it.id == habitId } ?: return null
        phoneHabits.firstOrNull { it.kind == local.habitKind }?.let { return it.id }
        return if (localOnly.any { it.id == habitId }) habitId else null
    }

    val seen = mutableSetOf<String>()
    val moments = mutableListOf<PhoneDocMoment>()
    fun add(m: PhoneDocMoment) {
        val habitId = resolve(m.habit_id) ?: return
        if (seen.add(m.id)) moments.add(m.copy(habit_id = habitId))
    }
    state.outbox.filterIsInstance<MomentChange>().forEach { add(PhoneDocMoment(it.id, it.habit_id, it.created_at, it.intensity, it.outcome, it.helpers)) }
    state.phone?.moments.orEmpty().forEach(::add)
    // Newest first; id breaks ties so every platform walks the same order.
    moments.sortWith(compareByDescending<PhoneDocMoment> { it.created_at }.thenBy { it.id })

    fun topHelpers(habitId: String): List<String> {
        // A LinkedHashMap keeps first-seen order, and the sort is stable, so equal counts stay in that order.
        val counts = LinkedHashMap<String, Int>()
        moments.filter { it.habit_id == habitId && it.outcome == "rode_it_out" }
            .forEach { m -> m.helpers.forEach { counts[it] = (counts[it] ?: 0) + 1 } }
        return counts.entries.sortedByDescending { it.value }.take(3).map { it.key }
    }

    fun reasons(habitId: String): List<String> {
        val all = state.phone?.reasons.orEmpty().sortedBy { it.sort_order }
        val own = all.filter { it.habit_id == habitId }
        return (own.ifEmpty { all.filter { it.habit_id == null } }).map { it.text }
    }

    fun daysSince(habitId: String, createdAt: String, lastUsedAt: String?): Int {
        var from = lastUsedAt
        for (m in moments) {
            if (m.habit_id == habitId && m.outcome == "used" && (from == null || m.created_at > from)) from = m.created_at
        }
        return daysBetween(from ?: createdAt)
    }

    return ScreenData(
        habits = phoneHabits.map { ScreenHabit(it.id, it.label, it.question, daysSince(it.id, it.created_at, it.last_used_at), topHelpers(it.id), reasons(it.id)) } +
            localOnly.map {
                ScreenHabit(
                    it.id, defaults.presetLabels[it.habitKind] ?: it.habitKind, defaults.presetQuestions[it.habitKind] ?: "",
                    daysSince(it.id, it.created_at, null), topHelpers(it.id), reasons(it.id),
                )
            },
        today = moments.filter { dayOf(it.created_at) == today }.map { ScreenMoment(it.id, it.habit_id, it.created_at, it.intensity) },
        feelingTags = state.phone?.feelingTags ?: defaults.feelingTags,
        helperTags = state.phone?.helperTags ?: defaults.helperTags,
    )
}
