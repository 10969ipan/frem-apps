package com.frem.frem

import android.content.Context
import android.graphics.*
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Handler
import android.os.Looper
import android.view.PixelCopy
import android.view.SurfaceView
import android.view.View
import kotlin.math.*

/** Samples only the camera surface, so guides never enter the capture. */
internal class CameraGuides(context: Context, private val source: SurfaceView) :
    View(context), SensorEventListener {
    val enabledGuides = mutableSetOf<String>()
    private val sensors = context.getSystemService(SensorManager::class.java)
    private val gravity = sensors.getDefaultSensor(Sensor.TYPE_GRAVITY)
        ?: sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
    val options = listOfNotNull("Grid", if (gravity != null) "Level" else null,
        "RGB", "Zebra", "Peak")
    private val handlerUi = Handler(Looper.getMainLooper())
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val path = Path()
    private val bins = Array(3) { IntArray(256) }
    private val colors = intArrayOf(0xffff6262.toInt(), 0xff57ff94.toInt(), 0xff65baff.toInt())
    private var roll = 0f
    private var active = false
    private var pending = false
    private var sample: Bitmap? = null
    private var marks: Bitmap? = null
    private var pixels = IntArray(0)
    private var brightness = IntArray(0)
    private val tick = Runnable { sampleFrame() }

    fun refresh(running: Boolean) {
        active = running
        sensors.unregisterListener(this)
        if (running && "Level" in enabledGuides) {
            sensors.registerListener(this, gravity, SensorManager.SENSOR_DELAY_UI)
        }
        removeCallbacks(tick)
        if (running && !pending) post(tick)
        invalidate()
    }

    private fun sampleFrame() {
        if (!active || pending || enabledGuides.none { it in listOf("RGB","Zebra","Peak") }) return
        if (width == 0 || height == 0 || !source.holder.surface.isValid) {
            postDelayed(tick, 200)
            return
        }
        val scale = 256f / max(width, height)
        val w = max(1, (width * scale).roundToInt())
        val h = max(1, (height * scale).roundToInt())
        if (sample?.width != w || sample?.height != h) {
            sample = Bitmap.createBitmap(w,h,Bitmap.Config.ARGB_8888)
            marks = Bitmap.createBitmap(w,h,Bitmap.Config.ARGB_8888)
            pixels = IntArray(w*h)
            brightness = IntArray(w*h)
        }
        pending = true
        try {
            PixelCopy.request(source, sample!!, { result ->
                pending = false
                if (active && result == PixelCopy.SUCCESS) {
                    analyze(w,h)
                    invalidate()
                }
                if (active) postDelayed(tick, 125)
            }, handlerUi)
        } catch (_: IllegalArgumentException) {
            pending = false
            if (active) postDelayed(tick, 250)
        }
    }

    private fun analyze(w: Int, h: Int) {
        sample!!.getPixels(pixels,0,w,0,0,w,h)
        bins.forEach { it.fill(0) }
        val zebra = "Zebra" in enabledGuides
        val peak = "Peak" in enabledGuides
        for (i in pixels.indices) {
            val c = pixels[i]
            val r = Color.red(c)
            val g = Color.green(c)
            val b = Color.blue(c)
            bins[0][r]++
            bins[1][g]++
            bins[2][b]++
            val y = (54*r + 183*g + 19*b) shr 8
            brightness[i] = y
            pixels[i] = when {
                zebra && y >= 245 && (i%w + i/w)%8 < 4 -> 0xba151515.toInt()
                peak && i >= w && i%w > 0 &&
                    abs(y-brightness[i-1])+abs(y-brightness[i-w]) > 85 -> 0xffff465e.toInt()
                else -> 0
            }
        }
        marks!!.setPixels(pixels,0,w,0,0,w,h)
    }

    override fun onSensorChanged(event: SensorEvent) {
        val x = event.values[0]
        val y = event.values[1]
        if (hypot(x,y) < 2f) return
        roll = ((Math.toDegrees(atan2(x,y).toDouble()) + 225) % 90 - 45).toFloat()
        invalidate()
    }
    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    override fun onDraw(canvas: Canvas) {
        if (!active) return
        val w = width.toFloat()
        val h = height.toFloat()
        if ("Zebra" in enabledGuides || "Peak" in enabledGuides) {
            marks?.let { canvas.drawBitmap(it,null,Rect(0,0,width,height),null) }
        }
        paint.style = Paint.Style.STROKE
        paint.color = 0x99ffffff.toInt()
        paint.strokeWidth = resources.displayMetrics.density
        if ("Grid" in enabledGuides) for (i in 1..2) {
            canvas.drawLine(w*i/3,0f,w*i/3,h,paint)
            canvas.drawLine(0f,h*i/3,w,h*i/3,paint)
        }
        if ("Level" in enabledGuides) {
            canvas.save()
            canvas.translate(w/2,h/2)
            canvas.drawLine(-w*.22f,0f,w*.22f,0f,paint)
            canvas.rotate(-roll)
            paint.color = if (abs(roll) < 1) Color.GREEN else Color.YELLOW
            paint.strokeWidth *= 2
            canvas.drawLine(-w*.16f,0f,w*.16f,0f,paint)
            canvas.restore()
        }
        if ("RGB" in enabledGuides) {
            val peak = max(1,bins.maxOf { it.maxOrNull() ?: 0 })
            val graph = min(w*.42f,h*.7f)
            paint.strokeWidth = resources.displayMetrics.density
            for (k in 0..2) {
                path.reset()
                paint.color = colors[k]
                for (i in 0..255) {
                    val x = w-12-graph*(1-i/255f)
                    val y = 12+graph*.43f*(1-sqrt(bins[k][i].toFloat()/peak))
                    if (i==0) path.moveTo(x,y) else path.lineTo(x,y)
                }
                canvas.drawPath(path,paint)
            }
        }
    }
}
