package com.freiolabs.knowme.wear.core

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.time.Instant
import java.time.ZoneId
import java.time.ZoneOffset

/**
 * Runs every `watch-shared/fixtures/watch-*.json` case through the Kotlin logic.
 * The same cases run against the TypeScript reference and the Swift app.
 */
class FixtureTest {
    // Gradle runs unit tests from wear/app.
    private val shared = File("../../watch-shared")

    @Serializable
    private class Event(val type: String, val habits: List<LocalHabit>? = null, val moment: WatchMoment? = null, val doc: PhoneDoc? = null)

    @Serializable
    private class Fixture(val name: String, val initial: WatchState, val events: List<Event>, val now: String)

    @Serializable
    private class Result(val state: WatchState, val watchDoc: WatchDoc, val view: ScreenData)

    @Serializable
    private class Preset(val label: String, val question: String)

    @Serializable
    private class CopyFile(val presets: Map<String, Preset>, val feelingTags: List<String>, val helperTags: List<String>)

    private val lenient = Json(WatchJson) { ignoreUnknownKeys = true }

    /** JSON with nulls dropped, so a missing key and an explicit null compare equal. */
    private fun normalized(value: JsonElement): JsonElement = when (value) {
        is JsonObject -> JsonObject(value.filterValues { it !is JsonNull }.mapValues { normalized(it.value) }.toSortedMap())
        is JsonArray -> JsonArray(value.map(::normalized))
        else -> value
    }

    private fun moment(id: String) = WatchMoment(id, "h", "2026-12-01T10:00:00.000Z", 5, "home", emptyList(), "used", emptyList())

    @Test
    fun everyWatchFixture() {
        val copy = lenient.decodeFromString(CopyFile.serializer(), File(shared, "copy.json").readText())
        val defaults = ScreenDefaults(copy.presets.mapValues { it.value.label }, copy.presets.mapValues { it.value.question }, copy.feelingTags, copy.helperTags)
        val files = File(shared, "fixtures").listFiles { f -> f.name.startsWith("watch-") && f.name.endsWith(".json") }!!.sortedBy { it.name }
        assertTrue("found ${files.size} fixtures", files.size >= 11)

        for (file in files) {
            val text = file.readText()
            val fixture = lenient.decodeFromString(Fixture.serializer(), text)
            var state = fixture.initial
            for (event in fixture.events) {
                state = when (event.type) {
                    "pickHabits" -> state.pickHabits(event.habits.orEmpty())
                    "logMoment" -> state.logMoment(event.moment!!)
                    "link" -> state.link()
                    "notNow" -> state.notNow()
                    "phoneDoc" -> state.apply(event.doc!!)
                    else -> error("${file.name}: unknown event ${event.type}")
                }
            }
            val view = screenData(state, Instant.parse(fixture.now), defaults, ZoneOffset.UTC)
            val actual = WatchJson.encodeToJsonElement(Result.serializer(), Result(state, state.watchDoc, view))
            val expected = Json.parseToJsonElement(text).jsonObject.getValue("expect")
            assertEquals(file.name, normalized(expected), normalized(actual))
        }
    }

    @Test
    fun nothingButTheIdIsPublishedBeforeLink() {
        val state = WatchState("w").logMoment(moment("m"))
        assertEquals(WatchDoc(watchId = "w", linked = false, outbox = emptyList()), state.watchDoc)
    }

    @Test
    fun longHistoryGoesInBatchesOldestFirst() {
        var state = WatchState("w")
        repeat(MAX_OUTBOX_PER_DOC + 50) { state = state.logMoment(moment("m$it")) }
        state = state.link()
        assertEquals(MAX_OUTBOX_PER_DOC, state.watchDoc.outbox.size)
        assertEquals(1, state.watchDoc.outbox.first().seq)
        state = state.apply(PhoneDoc(1, "p", PhoneAck("w", MAX_OUTBOX_PER_DOC), emptyList(), emptyList(), emptyList(), emptyList(), emptyList()))
        assertEquals((MAX_OUTBOX_PER_DOC + 1..MAX_OUTBOX_PER_DOC + 50).toList(), state.watchDoc.outbox.map { it.seq })
    }

    @Test
    fun timestampsMatchThePhoneFormat() {
        val instant = Instant.ofEpochMilli(1_796_342_400_123)
        val text = Timestamp.string(instant)
        assertEquals(24, text.length)
        assertTrue(text.endsWith(".123Z"))
        assertEquals(instant, Timestamp.instant(text))
    }

    @Test
    fun daysSinceUsesTheGivenTimeZone() {
        val state = WatchState("w").pickHabits(listOf(LocalHabit("h", "alcohol", "2026-12-03T04:30:00.000Z")))
        val defaults = ScreenDefaults(mapOf("alcohol" to "Alcohol"), mapOf("alcohol" to "?"), emptyList(), emptyList())
        val now = Instant.parse("2026-12-03T06:00:00.000Z")
        // 04:30 UTC is still December 2 in New York at 23:30, and 06:00 UTC is December 3 at 01:00.
        assertEquals(1, screenData(state, now, defaults, ZoneId.of("America/New_York")).habits[0].daysSince)
        assertEquals(0, screenData(state, now, defaults, ZoneOffset.UTC).habits[0].daysSince)
    }

    @Test
    fun aChangeSaysWhatItIsOnTheWire() {
        val state = WatchState("w").pickHabits(listOf(LocalHabit("h", "alcohol", "2026-12-01T10:00:00.000Z"))).logMoment(moment("m")).link()
        val wire = WatchJson.encodeToString(WatchDoc.serializer(), state.watchDoc)
        assertTrue(wire, wire.contains("\"kind\":\"habit\"") && wire.contains("\"kind\":\"moment\"") && wire.contains("\"v\":1"))
    }

    @Test
    fun theStoreKeepsAFirstRunIdRoundTripsAndSetsAnUnreadableFileAside() {
        val dir = File(System.getProperty("java.io.tmpdir"), "knowme-${System.nanoTime()}")
        val store = WatchStore(File(dir, "watch.json"))
        val first = store.load()
        assertFalse(first.watchId.isEmpty())
        assertEquals(first, store.load())

        val changed = first.pickHabits(listOf(LocalHabit("h", "alcohol", "2026-12-01T10:00:00.000Z"))).logMoment(moment("m"))
        store.save(changed)
        assertEquals(changed, store.load())

        File(dir, "watch.json").writeText("not json")
        assertTrue(store.load().outbox.isEmpty())
        val kept = dir.listFiles { f -> f.name.contains("unreadable") }!!
        assertEquals(1, kept.size)
        assertEquals("not json", kept[0].readText())
        dir.deleteRecursively()
    }
}
