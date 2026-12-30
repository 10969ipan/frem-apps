package com.frem.frem

import android.hardware.camera2.CameraCharacteristics as C
import android.hardware.camera2.CaptureRequest as R
import kotlin.math.exp
import kotlin.math.ln
import kotlin.math.roundToInt
import kotlin.math.roundToLong

/** ISO and shutter share the same AE switch. Focus is independent. */
internal class CameraSettings(private val info: C) {
    private val isoRange = info[C.SENSOR_INFO_SENSITIVITY_RANGE]
    private val timeRange = info[C.SENSOR_INFO_EXPOSURE_TIME_RANGE]
    private val evRange = info[C.CONTROL_AE_COMPENSATION_RANGE]
    private val evStep = info[C.CONTROL_AE_COMPENSATION_STEP]?.toFloat() ?: 0f
    private val near = info[C.LENS_INFO_MINIMUM_FOCUS_DISTANCE] ?: 0f
    private val af = info[C.CONTROL_AF_AVAILABLE_MODES] ?: intArrayOf()
    private val manual = info[C.REQUEST_AVAILABLE_CAPABILITIES]
        ?.contains(C.REQUEST_AVAILABLE_CAPABILITIES_MANUAL_SENSOR) == true &&
        isoRange != null && timeRange != null
    val modes = buildList {
        if (evRange != null && evRange.upper > evRange.lower && evStep > 0) add("EV")
        if (manual) { add("ISO"); add("S") }
        if (near > 0 && R.CONTROL_AF_MODE_OFF in af) add("MF")
    }
    private var manualExposure = false
    private var manualFocus = false
    private var iso = 100
    private var shutter = 10_000_000L
    private var focus = 0f
    private var ev = 0

    fun meter(sensitivity: Int?, exposure: Long?, distance: Float?) {
        if (!manualExposure) {
            iso = sensitivity ?: iso
            shutter = exposure ?: shutter
        }
        if (!manualFocus) focus = distance ?: focus
    }

    fun reset() {
        manualExposure = false
        manualFocus = false
        ev = 0
    }

    private fun limits(mode: String): Pair<Double, Double> = when (mode) {
        "ISO" -> isoRange!!.let { it.lower.toDouble() to it.upper.toDouble() }
        "S" -> timeRange!!.let {
            it.lower.toDouble() to it.clamp(500_000_000L).toDouble()
        }
        "MF" -> 0.0 to near.toDouble()
        else -> evRange!!.let { it.lower.toDouble() to it.upper.toDouble() }
    }

    fun position(mode: String): Int {
        val (lo, hi) = limits(mode)
        if (hi <= lo) return 0
        val value = when (mode) {
            "ISO" -> iso.toDouble()
            "S" -> shutter.toDouble()
            "MF" -> focus.toDouble()
            else -> ev.toDouble()
        }.coerceIn(lo, hi)
        val fraction = if (lo > 0) ln(value / lo) / ln(hi / lo) else (value - lo) / (hi - lo)
        return (fraction * 1000).roundToInt()
    }

    fun change(mode: String, position: Int) {
        val (lo, hi) = limits(mode)
        val t = position / 1000.0
        val v = if (lo > 0) lo * exp(t * ln(hi / lo)) else lo + t * (hi - lo)
        when (mode) {
            "EV" -> { manualExposure = false; ev = v.roundToInt() }
            "MF" -> { manualFocus = true; focus = v.toFloat() }
            "ISO" -> { manualExposure = true; iso = v.roundToInt() }
            "S" -> { manualExposure = true; shutter = v.roundToLong() }
        }
    }

    fun label(): String {
        val exposure = if (manualExposure) {
            "ISO $iso  1/${(1e9 / shutter).roundToInt()} s"
        } else "AE  %+.1f EV".format(ev * evStep)
        val distance = if (manualFocus) "MF %.2f D".format(focus) else if (near > 0) "AF" else ""
        return "$exposure    $distance"
    }

    fun applyTo(builder: R.Builder) = with(builder) {
        if (manualExposure) {
            set(R.CONTROL_AE_MODE, R.CONTROL_AE_MODE_OFF)
            set(R.SENSOR_SENSITIVITY, isoRange!!.clamp(iso))
            set(R.SENSOR_EXPOSURE_TIME, timeRange!!.clamp(shutter))
        } else {
            set(R.CONTROL_AE_MODE, R.CONTROL_AE_MODE_ON)
            if ("EV" in modes) set(R.CONTROL_AE_EXPOSURE_COMPENSATION, ev)
        }
        if (manualFocus) {
            set(R.CONTROL_AF_MODE, R.CONTROL_AF_MODE_OFF)
            set(R.LENS_FOCUS_DISTANCE, focus)
        } else if (R.CONTROL_AF_MODE_CONTINUOUS_PICTURE in af) {
            set(R.CONTROL_AF_MODE, R.CONTROL_AF_MODE_CONTINUOUS_PICTURE)
        }
    }
}
