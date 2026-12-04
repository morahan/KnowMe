package com.freiolabs.knowme.wear.ui

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import com.freiolabs.knowme.wear.generated.Brand
import com.freiolabs.knowme.wear.generated.Copy

/** SAFETY.md section 5: people over the app. One tap from Today. */
@Composable
fun SupportScreen() {
    val context = LocalContext.current
    // The row a watch could not open, so its number can be read out under it.
    var unreachable by rememberSaveable { mutableStateOf<Int?>(null) }
    val shape = RoundedCornerShape(Brand.radiusDp.dp)

    Page(Copy.supportTitle) {
        Quiet(Copy.supportBody)
        Copy.support.forEachIndexed { index, line ->
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = touchMin)
                    .clip(shape)
                    .background(Brand.surface)
                    .border(Brand.strokeDp.dp, Brand.border, shape)
                    .clickable(role = Role.Button) {
                        val action = if (line.url.startsWith("sms:")) Intent.ACTION_SENDTO else Intent.ACTION_DIAL
                        unreachable = try {
                            context.startActivity(Intent(action, Uri.parse(line.url)))
                            null
                        } catch (_: ActivityNotFoundException) {
                            index
                        }
                    }
                    .padding(horizontal = spaceSm, vertical = spaceXs),
                verticalArrangement = Arrangement.Center,
            ) {
                Body(line.label)
                // The digits are always on screen: not every watch can place a call.
                Quiet(if (line.number in line.label) line.detail else line.number)
            }
            if (unreachable == index) {
                Body(Copy.noPhoneTitle)
                Quiet(Copy.noPhoneBody.format(line.number))
            }
        }
    }
}
