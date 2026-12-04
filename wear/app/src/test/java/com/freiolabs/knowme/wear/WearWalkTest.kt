package com.freiolabs.knowme.wear

import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.junit4.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.printToString
import androidx.test.core.app.ActivityScenario
import com.freiolabs.knowme.wear.generated.Brand
import com.freiolabs.knowme.wear.generated.Copy
import com.github.takahirom.roborazzi.captureRoboImage
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.GraphicsMode
import java.io.File

/**
 * Walks the whole app the way a person would, with the real activity, on the JVM.
 * It is not a watch: haptics, the crown, and swipe-to-dismiss still need a real one (see TODO.md).
 * Screenshots land in dist/wear-walk/<device>/.
 */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class WearWalkTest {
    @get:Rule
    val rule = createEmptyComposeRule()

    @Test fun largeRound() = walk("large-round", LARGE_ROUND, 1f)
    @Test fun smallRound() = walk("small-round", SMALL_ROUND, 1f)
    @Test fun largeRoundLargestText() = walk("large-round-largest-text", LARGE_ROUND, LARGEST_TEXT)
    @Test fun smallRoundLargestText() = walk("small-round-largest-text", SMALL_ROUND, LARGEST_TEXT)

    private fun walk(device: String, qualifiers: String, fontScale: Float) {
        RuntimeEnvironment.setQualifiers(qualifiers)
        RuntimeEnvironment.setFontScale(fontScale)
        // Gradle runs unit tests from wear/app.
        val shots = File("../../dist/wear-walk/$device").apply { deleteRecursively(); mkdirs() }
        var count = 0
        fun shot(name: String) {
            checkTapTargets(name)
            rule.onRoot().captureRoboImage(File(shots, "%02d-%s.png".format(++count, name)).path)
        }
        fun see(text: String) = rule.onNodeWithText(text).scrollIntoView().assertExists()
        fun tap(text: String) = rule.onNodeWithText(text).scrollIntoView().performClick()
        // With the clock held, the test turns it in small steps: each step picks up what the last one
        // set off (a tap, a timer running out) and draws it.
        fun turn(ms: Long) {
            rule.waitForIdle()
            // Whole frames, because the test clock rounds every step up to one.
            repeat((ms / FRAMES_MS).toInt()) {
                rule.mainClock.advanceTimeBy(FRAMES_MS)
                rule.waitForIdle()
            }
        }
        fun intensity() = rule.onNodeWithTag("intensity").fetchSemanticsNode().config[SemanticsProperties.Text].single().text

        try {
            var app = ActivityScenario.launch(MainActivity::class.java)

            // A fresh install: Setup, with nothing picked.
            see(Copy.setupTitle)
            rule.onNodeWithText(Copy.done).scrollIntoView().assertIsNotEnabled()
            shot("setup")
            tap("Alcohol")
            shot("setup-picked")
            tap(Copy.done)

            // Today.
            see(Copy.daysSince)
            see(Copy.todayEmpty)
            see(Copy.moreOnPhone)
            rule.onNodeWithText("0").scrollIntoView()
            shot("today")

            // Log: No, with one feeling and one helper.
            tap(Copy.logMoment)
            see(Copy.logIntensity)
            assertEquals("5", intensity())
            tap("+")
            tap("+")
            assertEquals("7", intensity())
            repeat(8) { tap("+") }
            assertEquals("the number stops at 10", "10", intensity())
            repeat(3) { tap("−") }
            assertEquals("7", intensity())
            shot("log-intensity")
            tap(Copy.next)
            see(Copy.logContext)
            shot("log-context")
            tap("home")
            see(Copy.logFeelings)
            see(Copy.skip)
            tap("stressed")
            shot("log-feelings")
            tap(Copy.next)
            see("Did you have a drink?")
            val yes = rule.onNodeWithText(Copy.yes).fetchSemanticsNode().size
            val no = rule.onNodeWithText(Copy.no).fetchSemanticsNode().size
            assertEquals("Yes and No are the same size", yes, no)
            shot("log-outcome")
            tap(Copy.no)
            see(Copy.logHelpers)
            tap("walk")
            shot("log-helpers")
            tap(Copy.save)
            see(Copy.noted)
            shot("log-noted")
            rule.mainClock.advanceTimeBy(1500)
            see("1 ${Copy.momentToday}")

            // Log: Yes. It saves at once and the count goes to 0 days.
            tap(Copy.logMoment)
            tap(Copy.next)
            tap("work")
            tap(Copy.skip)
            tap(Copy.yes)
            see(Copy.noted)
            rule.mainClock.advanceTimeBy(1500)
            see("2 ${Copy.momentsToday}")
            shot("today-two")

            // I'm in it: what has helped, then the breath.
            tap(Copy.imInIt)
            see(Copy.whatHelps)
            see("walk")
            shot("in-it-words")
            // The breath never ends by itself, so from here the test turns the clock by hand.
            tap(Copy.next)
            rule.mainClock.autoAdvance = false
            turn(1000)
            see(Copy.breatheIn)
            see(Copy.through)
            shot("in-it-breath-start")
            // 4 seconds in, 6 seconds out, and round again. The checks sit well inside each phase.
            turn(2000)
            see(Copy.breatheIn)
            shot("in-it-breath-in")
            turn(2000)
            see(Copy.breatheOut)
            turn(4000)
            see(Copy.breatheOut)
            shot("in-it-breath-out")
            turn(1500)
            see(Copy.breatheIn)

            // Closed by the system mid-session: the next launch opens on the session.
            app.close()
            rule.mainClock.autoAdvance = true
            app = ActivityScenario.launch(MainActivity::class.java)
            see(Copy.whatHelps)
            tap(Copy.next)
            rule.mainClock.autoAdvance = false
            turn(1000)
            tap(Copy.through)
            turn(1000)
            rule.mainClock.autoAdvance = true
            see(Copy.whereNow)
            tap("−")
            assertEquals("4", intensity())
            shot("in-it-check")
            tap(Copy.save)
            see("3 ${Copy.momentsToday}")

            // Get support, one tap from Today. Every number is on screen.
            tap(Copy.supportTitle)
            see(Copy.supportBody)
            shot("support")
            for (line in Copy.support) see(line.label)
            see("1-800-662-4357")
            rule.onNodeWithText(Copy.support.last().label).scrollIntoView()
            shot("support-end")
            // A watch with nothing that can dial says so, under the row, with the number.
            shadowOf(RuntimeEnvironment.getApplication()).checkActivities(true)
            tap("SAMHSA Helpline")
            see(Copy.noPhoneTitle)
            see(Copy.noPhoneBody.format("1-800-662-4357"))
            shot("support-cannot-call")

            // Closed and opened again: everything is still there, and no session is waiting.
            app.close()
            app = ActivityScenario.launch(MainActivity::class.java)
            see("3 ${Copy.momentsToday}")
            shot("relaunched")
            app.close()
        } catch (failure: Throwable) {
            // What was on screen when it went wrong.
            runCatching { rule.onRoot().captureRoboImage(File(shots, "failure.png").path) }
            runCatching { File(shots, "failure.txt").writeText(rule.onRoot().printToString()) }
            throw failure
        }
    }

    /** Scrolls to a node when it sits in a scrolling page. Fixed pages have nothing to scroll. */
    private fun androidx.compose.ui.test.SemanticsNodeInteraction.scrollIntoView() = apply {
        try { performScrollTo() } catch (_: AssertionError) {}
    }

    /** Everything a finger can tap is at least the brand's minimum, both ways. */
    private fun checkTapTargets(screen: String) {
        val tappable = hasClickAction() or SemanticsMatcher.keyIsDefined(SemanticsProperties.ToggleableState)
        val nodes = rule.onAllNodes(tappable).fetchSemanticsNodes()
        assertTrue("$screen has something to tap", nodes.isNotEmpty() || screen == "log-noted")
        for (node in nodes) {
            val density = node.layoutInfo.density.density
            val width = node.size.width / density
            val height = node.size.height / density
            assertTrue(
                "$screen: ${node.config.getOrNull(SemanticsProperties.Text)} is $width x $height dp",
                width >= Brand.touchMinDp - 0.5f && height >= Brand.touchMinDp - 0.5f,
            )
        }
    }

    private companion object {
        const val LARGE_ROUND = "w227dp-h227dp-small-notlong-round-watch-xhdpi-keyshidden-nonav"
        const val SMALL_ROUND = "w192dp-h192dp-small-notlong-round-watch-xhdpi-keyshidden-nonav"

        /** Three 16 ms frames. */
        const val FRAMES_MS = 48L

        /** Past the largest text size Wear OS offers (1.24). */
        const val LARGEST_TEXT = 1.3f
    }
}
