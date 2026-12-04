package com.freiolabs.knowme.wear.core

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

// The watch link documents. Mirrors src/lib/watch/contract.ts field for field,
// which is why the names here are the wire names.

@Serializable
data class LocalHabit(val id: String, val habitKind: String, val created_at: String)

@Serializable
data class WatchMoment(
    val id: String,
    val habit_id: String,
    val created_at: String,
    val intensity: Int,
    val context: String,
    val feelings: List<String>,
    val outcome: String,
    val helpers: List<String>,
)

@Serializable
sealed class WatchChange {
    abstract val seq: Int
}

@Serializable
@SerialName("habit")
data class HabitChange(override val seq: Int, val id: String, val habitKind: String, val created_at: String) : WatchChange()

@Serializable
@SerialName("moment")
data class MomentChange(
    override val seq: Int,
    val id: String,
    val habit_id: String,
    val created_at: String,
    val intensity: Int,
    val context: String,
    val feelings: List<String>,
    val outcome: String,
    val helpers: List<String>,
) : WatchChange()

/** Written by the watch. `outbox` is empty until the person taps Link. */
@Serializable
data class WatchDoc(val v: Int = 1, val watchId: String, val linked: Boolean, val outbox: List<WatchChange>)

@Serializable
data class PhoneDocHabit(
    val id: String,
    val kind: String,
    val label: String,
    val question: String,
    val created_at: String,
    val last_used_at: String? = null,
)

@Serializable
data class PhoneDocReason(val id: String, val habit_id: String? = null, val text: String, val sort_order: Int)

@Serializable
data class PhoneDocMoment(
    val id: String,
    val habit_id: String,
    val created_at: String,
    val intensity: Int,
    val outcome: String,
    val helpers: List<String>,
)

@Serializable
data class PhoneAck(val watchId: String, val seq: Int)

/** Written by the phone, and only after it reads `linked: true`. */
@Serializable
data class PhoneDoc(
    val v: Int,
    val phoneId: String,
    val ack: PhoneAck? = null,
    val habits: List<PhoneDocHabit>,
    val reasons: List<PhoneDocReason>,
    val moments: List<PhoneDocMoment>,
    val feelingTags: List<String>,
    val helperTags: List<String>,
)

/** How many changes one WatchDoc carries. A longer history drains over several exchanges. */
const val MAX_OUTBOX_PER_DOC = 200

/** One JSON dialect for the link and for the watch's own file. A change says what it is in `kind`. */
val WatchJson = Json {
    classDiscriminator = "kind"
    encodeDefaults = true
    ignoreUnknownKeys = true
}
