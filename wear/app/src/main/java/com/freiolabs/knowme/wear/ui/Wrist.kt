package com.freiolabs.knowme.wear.ui

import android.content.Context
import android.os.VibrationEffect
import android.os.Vibrator

enum class WristTap(internal val effect: Int) {
    BreatheIn(VibrationEffect.EFFECT_CLICK),
    BreatheOut(VibrationEffect.EFFECT_TICK),
    Saved(VibrationEffect.EFFECT_DOUBLE_CLICK),
}

/** One short tap on the wrist. A watch with no motor stays silent. */
fun tapWrist(context: Context, tap: WristTap) {
    val motor = context.getSystemService(Vibrator::class.java) ?: return
    if (motor.hasVibrator()) motor.vibrate(VibrationEffect.createPredefined(tap.effect))
}
