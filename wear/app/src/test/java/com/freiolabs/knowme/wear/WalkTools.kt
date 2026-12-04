package com.freiolabs.knowme.wear

import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import com.freiolabs.knowme.wear.generated.Brand
import com.github.takahirom.roborazzi.captureRoboImage
import org.junit.Assert.assertTrue
import java.io.File

// What the walks share: find, tap, check, and photograph, the way a person would use the watch.

const val LARGE_ROUND = "w227dp-h227dp-small-notlong-round-watch-xhdpi-keyshidden-nonav"
const val SMALL_ROUND = "w192dp-h192dp-small-notlong-round-watch-xhdpi-keyshidden-nonav"

/** Past the largest text size Wear OS offers (1.24). */
const val LARGEST_TEXT = 1.3f

/** Scrolls to a node when it sits in a scrolling page. Fixed pages have nothing to scroll. */
fun SemanticsNodeInteraction.scrollIntoView() = apply {
    try { performScrollTo() } catch (_: AssertionError) {}
}

fun ComposeTestRule.see(text: String) = onNodeWithText(text).scrollIntoView().assertExists()

fun ComposeTestRule.tap(text: String) = onNodeWithText(text).scrollIntoView().performClick()

/** Everything a finger can tap is at least the brand's minimum, both ways. */
fun ComposeTestRule.checkTapTargets(screen: String) {
    val tappable = hasClickAction() or SemanticsMatcher.keyIsDefined(SemanticsProperties.ToggleableState)
    for (node in onAllNodes(tappable).fetchSemanticsNodes()) {
        val density = node.layoutInfo.density.density
        val width = node.size.width / density
        val height = node.size.height / density
        assertTrue(
            "$screen: ${node.config.getOrNull(SemanticsProperties.Text)} is $width x $height dp",
            width >= Brand.touchMinDp - 0.5f && height >= Brand.touchMinDp - 0.5f,
        )
    }
}

/** Numbered screenshots in dist/<walk>/<device>/, each after a tap-target check. */
class Shots(private val rule: ComposeTestRule, walk: String, device: String) {
    // Gradle runs unit tests from wear/app.
    val dir = File("../../dist/$walk/$device").apply { deleteRecursively(); mkdirs() }
    private var count = 0

    fun take(name: String) {
        rule.checkTapTargets(name)
        rule.onRoot().captureRoboImage(File(dir, "%02d-%s.png".format(++count, name)).path)
    }

    /** What was on screen when it went wrong. */
    fun failure() {
        runCatching { rule.onRoot().captureRoboImage(File(dir, "failure.png").path) }
    }
}
