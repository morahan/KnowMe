package com.freiolabs.knowme.wear.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.focusable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.input.rotary.onRotaryScrollEvent
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.wear.compose.foundation.rememberActiveFocusRequester
import androidx.wear.compose.foundation.rotary.RotaryScrollableDefaults
import androidx.wear.compose.foundation.rotary.rotaryScrollable
import androidx.wear.compose.material3.MaterialTheme
import androidx.wear.compose.material3.ScreenScaffold
import androidx.wear.compose.material3.Text
import com.freiolabs.knowme.wear.generated.Brand

internal val spaceXs = Brand.spaceXsDp.dp
internal val spaceSm = Brand.spaceSmDp.dp
internal val spaceMd = Brand.spaceMdDp.dp
internal val spaceLg = Brand.spaceLgDp.dp
internal val touchMin = Brand.touchMinDp.dp
/** How far the first and last rows of a page sit from a round screen's top and bottom. */
internal val roundEdge = spaceLg + spaceMd
private val stroke = Brand.strokeDp.dp
private val shape = RoundedCornerShape(Brand.radiusDp.dp)

/** A scrolling screen on the watch's true-black background. The crown scrolls it. */
@Composable
fun Page(title: String? = null, content: @Composable ColumnScope.() -> Unit) {
    // Not saved: coming back to a page starts at its top, under the clock, where it began.
    val scroll = remember { ScrollState(0) }
    ScreenScaffold(scrollState = scroll) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .rotaryScrollable(RotaryScrollableDefaults.behavior(scroll), rememberActiveFocusRequester())
                .verticalScroll(scroll)
                // Room for the clock above, and for the last row to clear a round screen's edge.
                .padding(horizontal = spaceSm, vertical = roundEdge),
            verticalArrangement = Arrangement.spacedBy(spaceSm),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            if (title != null) PageTitle(title)
            content()
        }
    }
}

@Composable
fun PageTitle(text: String, modifier: Modifier = Modifier) {
    Text(
        text,
        modifier = modifier.fillMaxWidth().padding(horizontal = spaceMd).semantics { heading() },
        color = Brand.text,
        textAlign = TextAlign.Center,
        style = MaterialTheme.typography.titleMedium,
    )
}

@Composable
fun Quiet(text: String, modifier: Modifier = Modifier) {
    Text(
        text,
        modifier = modifier.fillMaxWidth(),
        color = Brand.muted,
        textAlign = TextAlign.Center,
        style = MaterialTheme.typography.bodySmall,
    )
}

@Composable
fun Body(text: String, modifier: Modifier = Modifier) {
    Text(
        text,
        modifier = modifier.fillMaxWidth(),
        color = Brand.text,
        textAlign = TextAlign.Center,
        style = MaterialTheme.typography.bodyLarge,
    )
}

/** Theme rule 3: accent fill, onAccent text. */
@Composable
fun PrimaryButton(label: String, modifier: Modifier = Modifier, enabled: Boolean = true, onClick: () -> Unit) {
    Box(
        modifier = modifier
            .fillMaxWidth()
            .heightIn(min = touchMin)
            .alpha(if (enabled) 1f else 0.6f)
            .clip(shape)
            .background(Brand.accent)
            .clickable(enabled = enabled, role = Role.Button, onClick = onClick)
            .padding(horizontal = spaceSm, vertical = spaceXs),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            label,
            color = Brand.onAccent,
            textAlign = TextAlign.Center,
            style = MaterialTheme.typography.bodyLarge.copy(fontWeight = FontWeight.SemiBold),
        )
    }
}

/** Theme rule 3: text only, no border. */
@Composable
fun QuietButton(label: String, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Box(
        modifier = modifier
            .fillMaxWidth()
            .heightIn(min = touchMin)
            .clip(shape)
            .clickable(role = Role.Button, onClick = onClick)
            .padding(horizontal = spaceSm, vertical = spaceXs),
        contentAlignment = Alignment.Center,
    ) {
        Text(label, color = Brand.text, textAlign = TextAlign.Center, style = MaterialTheme.typography.bodyLarge)
    }
}

@Composable
private fun ChipFace(label: String, selected: Boolean, modifier: Modifier) {
    Box(
        modifier = modifier
            .heightIn(min = touchMin)
            .clip(shape)
            .background(if (selected) Brand.accent else Brand.surface)
            .border(stroke, if (selected) Brand.accent else Brand.border, shape)
            .padding(horizontal = spaceSm, vertical = spaceXs),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            label,
            color = if (selected) Brand.onAccent else Brand.text,
            textAlign = TextAlign.Center,
            style = MaterialTheme.typography.bodyLarge,
        )
    }
}

/** A choice that moves on when tapped. Theme rule 4: an outline and text. */
@Composable
fun Chip(label: String, modifier: Modifier = Modifier.fillMaxWidth(), onClick: () -> Unit) {
    ChipFace(label, false, modifier.clip(shape).clickable(role = Role.Button, onClick = onClick))
}

/** A choice that stays on the page. Theme rule 4: off is an outline and text, on is an accent fill. */
@Composable
fun ToggleChip(label: String, selected: Boolean, modifier: Modifier = Modifier.fillMaxWidth(), onToggle: () -> Unit) {
    ChipFace(label, selected, modifier.clip(shape).toggleable(selected, role = Role.Checkbox) { onToggle() })
}

/** One question, one number, one button. It does not scroll, so the crown is free to turn the number. */
@Composable
fun IntensityPage(title: String, value: Int, onValue: (Int) -> Unit, action: String, onAction: () -> Unit) {
    ScreenScaffold {
        Column(
            modifier = Modifier.fillMaxSize().padding(horizontal = spaceMd).padding(top = spaceLg, bottom = spaceSm),
            verticalArrangement = Arrangement.SpaceBetween,
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            PageTitle(title)
            IntensityControl(value, onValue)
            PrimaryButton(action, Modifier.padding(horizontal = spaceLg), onClick = onAction)
        }
    }
}

/** 1 to 10 with the crown, or the two buttons. */
@Composable
fun IntensityControl(value: Int, onValue: (Int) -> Unit) {
    val current by rememberUpdatedState(value)
    val focus = rememberActiveFocusRequester()
    // One step for each tap target's worth of crown travel.
    val stepPx = with(LocalDensity.current) { touchMin.toPx() }
    var travel by remember { mutableFloatStateOf(0f) }
    fun move(by: Int) = onValue((current + by).coerceIn(1, 10))

    Row(
        modifier = Modifier
            .fillMaxWidth()
            .onRotaryScrollEvent { event ->
                travel += event.verticalScrollPixels
                while (travel >= stepPx) { travel -= stepPx; move(1) }
                while (travel <= -stepPx) { travel += stepPx; move(-1) }
                true
            }
            .focusRequester(focus)
            .focusable(),
        horizontalArrangement = Arrangement.spacedBy(spaceSm),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Step("−") { move(-1) }
        Text(
            "$value",
            modifier = Modifier.weight(1f).testTag("intensity"),
            color = Brand.text,
            textAlign = TextAlign.Center,
            style = MaterialTheme.typography.displayMedium,
        )
        Step("+") { move(1) }
    }
}

@Composable
private fun Step(symbol: String, onClick: () -> Unit) {
    Box(
        modifier = Modifier
            .size(touchMin)
            .clip(CircleShape)
            .background(Brand.surface)
            .border(stroke, Brand.border, CircleShape)
            .clickable(role = Role.Button, onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Text(symbol, color = Brand.text, style = MaterialTheme.typography.titleMedium)
    }
}
