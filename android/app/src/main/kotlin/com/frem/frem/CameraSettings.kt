package com.frem.frem

import android.hardware.camera2.CameraCharacteristics as C
import android.hardware.camera2.CaptureRequest as R
import android.hardware.camera2.params.RggbChannelVector
import android.hardware.camera2.params.ColorSpaceTransform
import android.os.Build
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
    val canLockExposure = info[C.CONTROL_AE_LOCK_AVAILABLE] == true
    val canLockFocus = near > 0 && R.CONTROL_AF_MODE_OFF in af
    var exposureLock = false
    var focusLock = false
    private var kelvin = 0
    private var transform: ColorSpaceTransform? = null
    var zoom = 1f
        private set
    private val zoomRange = if (Build.VERSION.SDK_INT >= 30) info[C.CONTROL_ZOOM_RATIO_RANGE] else null
    val ratios = listOfNotNull(zoomRange?.lower?.takeIf { it < 1f }, 1f, 2f, 3f, 5f)
        .filter { zoomRange?.contains(it) == true }
    fun selectZoom(value: Float) { zoom = value }
    val modes = buildList {
        if (evRange != null && evRange.upper > evRange.lower && evStep > 0) add("EV")
        if (manual) { add("ISO"); add("S") }
        if (info[C.REQUEST_AVAILABLE_CAPABILITIES]?.contains(
            C.REQUEST_AVAILABLE_CAPABILITIES_MANUAL_POST_PROCESSING) == true &&
            info[C.CONTROL_AWB_AVAILABLE_MODES]?.contains(R.CONTROL_AWB_MODE_OFF) == true) add("WB")
        if (near > 0 && R.CONTROL_AF_MODE_OFF in af) add("MF")
    }
    private var manualExposure = false
    private var manualFocus = false
    val autofocusEnabled get() = !manualFocus && !focusLock
    val canTriggerFocus = R.CONTROL_AF_MODE_AUTO in af
    val needsFocusTrigger = canTriggerFocus && R.CONTROL_AF_MODE_CONTINUOUS_PICTURE !in af

    private var iso = 100
    private var shutter = 10_000_000L
    private var focus = 0f
    private var ev = 0

    fun meter(sensitivity: Int?, exposure: Long?, distance: Float?, matrix: ColorSpaceTransform?) {
        if (kelvin == 0 && matrix != null) transform = matrix
        if (!manualExposure) {
            iso = sensitivity ?: iso
            shutter = exposure ?: shutter
        }
        if (!manualFocus && !focusLock) focus = distance ?: focus
    }

    fun toggleExposure() {
        manualExposure = false
        exposureLock = !exposureLock
    }
    fun toggleFocus() {
        manualFocus = false
        focusLock = !focusLock
    }

    fun reset() {
        manualExposure = false
        manualFocus = false
        exposureLock = false
        focusLock = false
        kelvin = 0
        ev = 0
    }

    private fun limits(mode: String): Pair<Double, Double> = when (mode) {
        "ISO" -> isoRange!!.let { it.lower.toDouble() to it.upper.toDouble() }
        "S" -> timeRange!!.let {
            it.lower.toDouble() to it.clamp(500_000_000L).toDouble()
        }
        "WB" -> 2500.0 to 9000.0
        "MF" -> 0.0 to near.toDouble()
        else -> evRange!!.let { it.lower.toDouble() to it.upper.toDouble() }
    }

    fun position(mode: String): Int {
        val (lo, hi) = limits(mode)
        if (hi <= lo) return 0
        val value = when (mode) {
            "ISO" -> iso.toDouble()
            "S" -> shutter.toDouble()
            "WB" -> if (kelvin == 0) 5400.0 else kelvin.toDouble()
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
        if (mode in listOf("EV","ISO","S")) exposureLock = false
        when (mode) {
            "WB" -> kelvin = (v / 50).roundToInt() * 50
            "EV" -> { manualExposure = false; ev = v.roundToInt() }
            "MF" -> { focusLock = false; manualFocus = true; focus = v.toFloat() }
            "ISO" -> { manualExposure = true; iso = v.roundToInt() }
            "S" -> { manualExposure = true; shutter = v.roundToLong() }
        }
    }

    fun reading(key: String): String {
        val prefix = if (manualExposure) "" else "A "
        return when (key) {
            "ISO" -> "$prefix$iso"
            "S" -> if (shutter >= 1_000_000_000L) "%s%.1fs".format(prefix, shutter / 1e9)
                else "${prefix}1/${(1e9 / shutter.coerceAtLeast(1)).roundToInt()}"
            "EV" -> if (manualExposure) "\u2014" else "%+.1f".format(ev * evStep)
            "MF" -> if (manualFocus) "%.1f D".format(focus) else if (focusLock) "AF-L" else "AF"
            "WB" -> if (kelvin == 0) "Auto" else "${kelvin}K"
            else -> ""
        }
    }

    fun applyTo(builder: R.Builder) = with(builder) {
        if (Build.VERSION.SDK_INT >= 30 && zoomRange != null) set(R.CONTROL_ZOOM_RATIO, zoom)
        if (kelvin != 0) {
            // Approximate gains around daylight. Actual spectral response varies by sensor.
            val t = kelvin / 5400f
            set(R.CONTROL_AWB_MODE, R.CONTROL_AWB_MODE_OFF)
            set(R.COLOR_CORRECTION_MODE, R.COLOR_CORRECTION_MODE_TRANSFORM_MATRIX)
            set(R.COLOR_CORRECTION_GAINS, RggbChannelVector((2f*t).coerceIn(1f,4f),1f,1f,(1.7f/t).coerceIn(1f,4f)))
            transform?.let { set(R.COLOR_CORRECTION_TRANSFORM,it) }
        }
        if (manualExposure) {
            set(R.CONTROL_AE_MODE, R.CONTROL_AE_MODE_OFF)
            set(R.SENSOR_SENSITIVITY, isoRange!!.clamp(iso))
            set(R.SENSOR_EXPOSURE_TIME, timeRange!!.clamp(shutter))
        } else {
            set(R.CONTROL_AE_MODE, R.CONTROL_AE_MODE_ON)
            if (canLockExposure) set(R.CONTROL_AE_LOCK,exposureLock)
            if ("EV" in modes) set(R.CONTROL_AE_EXPOSURE_COMPENSATION, ev)
        }
        if (manualFocus || focusLock) {
            set(R.CONTROL_AF_MODE, R.CONTROL_AF_MODE_OFF)
            set(R.LENS_FOCUS_DISTANCE, focus)
        } else if (R.CONTROL_AF_MODE_CONTINUOUS_PICTURE in af) {
            set(R.CONTROL_AF_MODE, R.CONTROL_AF_MODE_CONTINUOUS_PICTURE)
        } else if (canTriggerFocus) {
            set(R.CONTROL_AF_MODE, R.CONTROL_AF_MODE_AUTO)
        } else if (R.CONTROL_AF_MODE_CONTINUOUS_VIDEO in af) {
            set(R.CONTROL_AF_MODE, R.CONTROL_AF_MODE_CONTINUOUS_VIDEO)
        }
    }
}
