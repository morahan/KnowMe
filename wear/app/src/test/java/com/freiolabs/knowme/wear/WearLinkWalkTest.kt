package com.freiolabs.knowme.wear

import androidx.activity.ComponentActivity
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithText
import com.freiolabs.knowme.wear.core.HabitChange
import com.freiolabs.knowme.wear.core.MomentChange
import com.freiolabs.knowme.wear.core.PhoneAck
import com.freiolabs.knowme.wear.core.PhoneDoc
import com.freiolabs.knowme.wear.core.PhoneDocHabit
import com.freiolabs.knowme.wear.core.PhoneDocMoment
import com.freiolabs.knowme.wear.core.Timestamp
import com.freiolabs.knowme.wear.core.WatchDoc
import com.freiolabs.knowme.wear.core.WatchStore
import com.freiolabs.knowme.wear.generated.Copy
import com.freiolabs.knowme.wear.link.PhoneLink
import com.freiolabs.knowme.wear.ui.App
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File
import java.time.Instant

/**
 * Walks the watch's half of the link with a stand-in for the phone: what the watch shows, when it
 * asks, and exactly what it would send. The Data Layer itself needs a real watch and phone (TODO.md).
 * Screenshots land in dist/wear-link-walk/<device>/.
 */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(qualifiers = SMALL_ROUND)
class WearLinkWalkTest {
    @get:Rule
    val rule = createAndroidComposeRule<ComponentActivity>()

    /** Records what the watch sends, and plays the phone's part on request. */
    private class StandInPhone : PhoneLink {
        override var onPhoneDoc: ((PhoneDoc) -> Unit)? = null
        override var onPhoneApp: ((Boolean) -> Unit)? = null
        override var latest: PhoneDoc? = null
        val sent = mutableListOf<WatchDoc>()

        override fun start() {}

        override fun publish(doc: WatchDoc) {
            sent += doc
        }

        fun appInstalled() = onPhoneApp?.invoke(true)

        fun answers(doc: PhoneDoc) {
            latest = doc
            onPhoneDoc?.invoke(doc)
        }
    }

    private val app get() = RuntimeEnvironment.getApplication()
    private val file = File(app.filesDir, "link-walk.json")
    private fun model(phone: PhoneLink) = AppModel(WatchStore(file), app.getSharedPreferences("link-walk", 0), phone)

    /** The phone's copy: its own Alcohol habit, `moments` moments from today, and what it has taken from the watch. */
    private fun phoneDoc(phoneId: String, watchId: String, ackSeq: Int, moments: Int): PhoneDoc {
        val now = Timestamp.string(Instant.now())
        return PhoneDoc(
            v = 1,
            phoneId = phoneId,
            ack = PhoneAck(watchId, ackSeq),
            habits = listOf(PhoneDocHabit("phone-habit", "alcohol", "Alcohol", "Did you have a drink?", now)),
            reasons = emptyList(),
            moments = List(moments) { PhoneDocMoment("phone-moment-$it", "phone-habit", now, 5, "rode_it_out", emptyList()) },
            feelingTags = Copy.feelingTags,
            helperTags = Copy.helperTags,
        )
    }

    private fun logOne() {
        rule.tap(Copy.logMoment)
        rule.tap(Copy.next)
        rule.tap("home")
        rule.tap(Copy.skip)
        rule.tap(Copy.yes)
        rule.see(Copy.noted)
        rule.mainClock.advanceTimeBy(1500)
    }

    @Test
    fun theLinkFromTheWatchSide() {
        val shots = Shots(rule, "wear-link-walk", "small-round")
        val phone = StandInPhone()
        val model = model(phone)
        rule.setContent { App(model) }
        try {
            // A watch used alone. Nothing is sent, and nothing on Today mentions a link.
            rule.tap("Alcohol")
            rule.tap(Copy.done)
            logOne()
            rule.see("1 ${Copy.momentToday}")
            rule.onNodeWithText(Copy.linkOffer).assertDoesNotExist()
            assertTrue("nothing sent before Link", phone.sent.isEmpty())

            // The phone app arrives. The watch asks once.
            phone.appInstalled()
            rule.see(Copy.linkTitle)
            rule.see(Copy.linkBody)
            val link = rule.onNodeWithText(Copy.link).fetchSemanticsNode().size
            val notNow = rule.onNodeWithText(Copy.notNow).fetchSemanticsNode().size
            assertEquals("Link and Not now are the same size", link, notNow)
            shots.take("asked")

            // Not now: back on Today, still nothing sent, and a row to change the answer.
            rule.tap(Copy.notNow)
            rule.see(Copy.linkOffer)
            assertTrue("nothing sent after Not now", phone.sent.isEmpty())
            assertFalse(model.linked)
            shots.take("today-not-linked")

            // Link, from the row. The watch sends what it has: the habit and the moment.
            rule.tap(Copy.linkOffer)
            rule.see(Copy.linkTitle)
            rule.tap(Copy.link)
            rule.see(Copy.linked)
            val first = phone.sent.last()
            assertTrue(first.linked)
            assertEquals(listOf(HabitChange::class, MomentChange::class), first.outbox.map { it::class })
            shots.take("today-linked")

            // The phone answers with 3 moments of its own plus the watch's 1. Today shows all 4 under one habit.
            phone.answers(phoneDoc("phone-1", first.watchId, ackSeq = 2, moments = 4))
            rule.see("4 ${Copy.momentsToday}")
            assertEquals("one habit, the phone's", 1, model.screen.habits.size)

            // A moment logged on the watch after linking goes out alone.
            logOne()
            assertEquals(listOf(3), phone.sent.last().outbox.map { it.seq })
            rule.see("5 ${Copy.momentsToday}")

            // The phone app is deleted and installed again. Its new document is not taken: the watch
            // tells the phone to stop, and asks again.
            phone.answers(phoneDoc("phone-2", first.watchId, ackSeq = 0, moments = 0))
            rule.see(Copy.linkTitle)
            assertFalse(model.linked)
            assertFalse("one last document says not linked", phone.sent.last().linked)
            assertTrue("and carries nothing", phone.sent.last().outbox.isEmpty())
            assertEquals("the watch keeps what it already had", 5, model.screen.today.size)
            shots.take("asked-again")

            // Yes again: the new phone is the one agreed to, and what it never confirmed goes to it.
            rule.tap(Copy.link)
            rule.see(Copy.linked)
            assertTrue(model.linked)
            assertEquals(listOf(3), phone.sent.last().outbox.map { it.seq })
            rule.see("1 ${Copy.momentToday}")
        } catch (failure: Throwable) {
            shots.failure()
            throw failure
        }
    }

    @Test
    fun theQuestionWaitsForToday() {
        val phone = StandInPhone()
        val model = model(phone)
        rule.setContent { App(model) }
        rule.tap("Alcohol")
        rule.tap(Copy.done)

        // The phone app turns up while a log is half made. The log stays on screen.
        rule.tap(Copy.logMoment)
        rule.see(Copy.logIntensity)
        phone.appInstalled()
        rule.see(Copy.logIntensity)
        rule.onNodeWithText(Copy.linkTitle).assertDoesNotExist()

        // Back on Today, the question comes.
        rule.activityRule.scenario.onActivity { it.onBackPressedDispatcher.onBackPressed() }
        rule.see(Copy.linkTitle)
    }

    @Test
    fun askedOnceAndNeverNagged() {
        val first = StandInPhone()
        val model = model(first)
        rule.setContent { App(model) }
        rule.tap("Alcohol")
        rule.tap(Copy.done)
        first.appInstalled()
        rule.see(Copy.linkTitle)
        // Back, without an answer.
        rule.activityRule.scenario.onActivity { it.onBackPressedDispatcher.onBackPressed() }
        rule.see(Copy.linkOffer)
        assertTrue(first.sent.isEmpty())

        // The next launch, with the phone app still there, does not ask again.
        val second = StandInPhone()
        val relaunched = model(second)
        second.appInstalled()
        assertFalse(relaunched.askingToLink)
        assertTrue(relaunched.phoneHasApp)
    }
}
