package com.frem.frem

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.camera2.params.MeteringRectangle
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.LayerDrawable
import android.content.res.ColorStateList
import android.os.SystemClock
import android.graphics.ImageFormat
import android.hardware.camera2.*
import android.hardware.camera2.CameraCharacteristics as C
import android.media.ImageReader
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Size
import android.view.*
import android.widget.*
import java.io.File
import kotlin.concurrent.thread
import kotlin.math.abs
import kotlin.math.min

@Suppress("DEPRECATION")
class CameraActivity : Activity(), SurfaceHolder.Callback {
    private val basic by lazy { intent.getBooleanExtra("basic", false) }
    private lateinit var focusMarker: View
    private var focusRegion: MeteringRectangle? = null
    private val restoreFocus = Runnable {
        focusRegion = null
        focusMarker.visibility = View.GONE
        if (!shooting && session != null) repeatPreview()
    }
    private val main = Handler(Looper.getMainLooper())
    private val manager by lazy { getSystemService(CameraManager::class.java) }
    private lateinit var preview: SurfaceView
    private lateinit var frame: FrameLayout
    private lateinit var shutter: Button
    private lateinit var lens: Button
    private lateinit var zoomBar: LinearLayout
    private var lastReading = 0L
    private val accent = Color.rgb(255, 216, 48)
    private fun dp(n: Int) = (n * resources.displayMetrics.density).toInt()
    private fun circle(fill: Int) = GradientDrawable().apply {
        shape = GradientDrawable.OVAL
        setColor(fill)
    }
    private lateinit var controls: LinearLayout
    private lateinit var slider: SeekBar
    private lateinit var settings: CameraSettings
    private lateinit var tools: LinearLayout
    private lateinit var guides: CameraGuides
    private var rawEnabled = false
    private var raw: RawShot? = null
    private var rawDone = false
    private var savedPhoto: File? = null
    private var mode = ""
    private var facing = C.LENS_FACING_BACK
    private var active = false
    private var opening = false
    private var shooting = false
    private var generation = 0
    private var device: CameraDevice? = null
    private var session: CameraCaptureSession? = null
    private var reader: ImageReader? = null
    private var rotation = 0
    private var previewSize: Size? = null
    private val timeout = Runnable { fail() }

    private fun button(label: String, action: () -> Unit) = Button(this).apply {
        text = label
        setTextColor(Color.WHITE)
        textSize = 12f
        isAllCaps = false
        setPadding(0, 0, 0, 0)
        minHeight = 0
        minimumHeight = 0
        minWidth = 0
        minimumWidth = 0
        setBackgroundColor(Color.TRANSPARENT)
        setOnClickListener { action() }
    }

    private fun row() = LinearLayout(this).apply { gravity = Gravity.CENTER }
    private fun weight() = LinearLayout.LayoutParams(0, -2, 1f)

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.rgb(15, 15, 16))
            fitsSystemWindows = true
        }
        tools = row()
        root.addView(tools, LinearLayout.LayoutParams(-1, dp(50)))
        frame = FrameLayout(this)
        frame.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ -> fitPreview() }
        preview = SurfaceView(this)
        preview.holder.addCallback(this)
        frame.addView(preview)
        guides = CameraGuides(this, preview)
        frame.addView(guides)
        focusMarker = View(this).apply {
            visibility = View.GONE
            background = android.graphics.drawable.GradientDrawable().apply {
                shape = android.graphics.drawable.GradientDrawable.OVAL
                setStroke(dp(2), accent)
            }
        }
        frame.addView(focusMarker, FrameLayout.LayoutParams(dp(52), dp(52)))
        root.addView(frame, LinearLayout.LayoutParams(-1, 0, 1f))
        frame.setBackgroundColor(Color.BLACK)
        zoomBar = row().apply {
            background = GradientDrawable().apply {
                cornerRadius = dp(24).toFloat()
                setColor(0x88000000.toInt())
            }
            setPadding(dp(3), dp(3), dp(3), dp(3))
        }
        frame.addView(zoomBar, FrameLayout.LayoutParams(-2, -2,
            Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL).apply { bottomMargin = dp(8) })
        slider = SeekBar(this).apply {
            minimumHeight = (48 * resources.displayMetrics.density).toInt()
            progressTintList = ColorStateList.valueOf(accent)
            thumbTintList = ColorStateList.valueOf(accent)
            max = 1000
            visibility = View.GONE
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onStartTrackingTouch(bar: SeekBar) {}
                override fun onStopTrackingTouch(bar: SeekBar) {}
                override fun onProgressChanged(bar: SeekBar, progress: Int, user: Boolean) {
                    if (user && session != null && !shooting && mode.isNotEmpty()) {
                        settings.change(mode, progress)
                        repeatPreview()
                    }
                }
            })
        }
        if (!basic) root.addView(slider)
        controls = row()
        if (!basic) root.addView(controls, LinearLayout.LayoutParams(-1, dp(58)))
        shutter = button("") { capture() }.apply {
            contentDescription = getString(R.string.camera_capture)
            background = LayerDrawable(arrayOf(circle(0xff363638.toInt()), circle(Color.WHITE))).apply {
                setLayerInset(1, dp(6), dp(6), dp(6), dp(6))
            }
            isEnabled = false
        }
        lens = button("\u21bb") {
            if (!shooting && session != null) {
                rawEnabled = false
                facing = if (facing == C.LENS_FACING_BACK) C.LENS_FACING_FRONT else C.LENS_FACING_BACK
                closeCamera()
                openCamera()
            }
        }.apply { contentDescription = getString(R.string.camera_switch) }
        fun side(item: Button) = FrameLayout(this).apply {
            item.textSize = 26f
            item.background = circle(0xff303033.toInt())
            addView(item, FrameLayout.LayoutParams(dp(48), dp(48), Gravity.CENTER))
        }
        root.addView(row().apply {
            addView(side(button("\u00d7") { finish() }.apply {
                contentDescription = getString(android.R.string.cancel)
            }), weight())
            addView(shutter, LinearLayout.LayoutParams(dp(78), dp(78)))
            addView(side(lens), weight())
        }, LinearLayout.LayoutParams(-1, dp(108)))
        setContentView(root)
        if (checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(Manifest.permission.CAMERA), 1)
        }
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        if (results.firstOrNull() == PackageManager.PERMISSION_GRANTED) openCamera()
        else fail("permission")
    }

    override fun onResume() { super.onResume(); active = true; openCamera() }
    override fun onPause() { active = false; closeCamera(); super.onPause() }
    override fun surfaceCreated(holder: SurfaceHolder) = openCamera()
    override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {}
    override fun surfaceDestroyed(holder: SurfaceHolder) = closeCamera()

    private fun closeCamera() {
        generation++
        main.removeCallbacks(restoreFocus)
        focusRegion = null
        focusMarker.visibility = View.GONE
        preview.setOnTouchListener(null)
        guides.refresh(false)
        raw?.close()
        raw = null
        savedPhoto?.delete()
        savedPhoto = null
        main.removeCallbacks(timeout)
        opening = false
        shooting = false
        shutter.isEnabled = false
        session?.close()
        session = null
        device?.close()
        device = null
        reader?.close()
        reader = null
    }

    private fun fail(reason: String = "unavailable") {
        if (isFinishing) return
        setResult(RESULT_CANCELED, Intent().putExtra("error", reason))
        finish()
    }

    private fun configureTools(rawAvailable: Boolean, jpeg: Size) {
        tools.removeAllViews()
        zoomBar.removeAllViews()
        fun top(title: String, action: () -> Unit): Button {
            val item = button(title) {
                if (!shooting && session != null) action()
            }
            tools.addView(item, LinearLayout.LayoutParams(0, -1, 1f))
            return item
        }
        val grid = top("\u229e") {
            toggleGuide("Grid")
            refreshTools()
        }
        grid.textSize = 23f
        grid.contentDescription = getString(R.string.camera_grid)
        top("%.1f MP".format(jpeg.width.toLong() * jpeg.height / 1e6)) {}.isClickable = false
        if (!basic) {
            top("AUTO") {
                settings.reset()
                focusRegion = null
                focusMarker.visibility = View.GONE
                mode = ""
                slider.visibility = View.GONE
                repeatPreview(triggerFocus = settings.needsFocusTrigger)
            }
        }
        val format = top(if (rawEnabled) "RAW+J" else "JPEG") {
            if (rawAvailable && !basic) {
                rawEnabled = !rawEnabled
                closeCamera()
                openCamera()
            }
        }
        format.isClickable = rawAvailable && !basic
        if (rawEnabled) format.setTextColor(accent)
        if (!basic) {
            val more = top("\u2022\u2022\u2022") { showOptions() }
            more.contentDescription = getString(R.string.camera_options)
        }
        for (ratio in settings.ratios) {
            val label = if (ratio % 1f == 0f) "${ratio.toInt()}\u00d7" else "%.1f\u00d7".format(ratio)
            zoomBar.addView(button(label) {
                if (!shooting && session != null) {
                    settings.selectZoom(ratio)
                    repeatPreview()
                    refreshTools()
                }
            }.apply { tag = ratio }, LinearLayout.LayoutParams(dp(44), dp(44)))
        }
        zoomBar.visibility = if (settings.ratios.size > 1) View.VISIBLE else View.GONE
        refreshTools()
    }

    private fun toggleGuide(key: String) {
        if (!guides.enabledGuides.add(key)) guides.enabledGuides.remove(key)
        guides.refresh(true)
    }

    private fun showOptions() {
        val options = guides.options.filter { it != "Grid" }.toMutableList()
        if (settings.canLockExposure) options.add("AE-L")
        if (settings.canLockFocus) options.add("AF-L")
        val checked = options.map {
            when (it) {
                "AE-L" -> settings.exposureLock
                "AF-L" -> settings.focusLock
                else -> it in guides.enabledGuides
            }
        }.toBooleanArray()
        android.app.AlertDialog.Builder(this, android.R.style.Theme_Material_Dialog_Alert)
            .setTitle(R.string.camera_options)
            .setMultiChoiceItems(options.toTypedArray(), checked) { _, i, _ ->
                when (val key = options[i]) {
                    "AE-L" -> { settings.toggleExposure(); repeatPreview() }
                    "AF-L" -> { settings.toggleFocus(); repeatPreview() }
                    else -> toggleGuide(key)
                }
            }.setPositiveButton(android.R.string.ok, null).show()
    }

    private fun refreshTools() {
        (tools.getChildAt(0) as? Button)?.apply {
            isSelected = "Grid" in guides.enabledGuides
            setTextColor(if (isSelected) accent else Color.WHITE)
        }
        for (i in 0 until zoomBar.childCount) {
            val item = zoomBar.getChildAt(i) as Button
            item.isSelected = item.tag == settings.zoom
            item.background = circle(if (item.isSelected) accent else Color.TRANSPARENT)
            item.setTextColor(if (item.isSelected) Color.BLACK else Color.WHITE)
        }
    }

    private fun configureControls() {
        mode = ""
        slider.visibility = View.GONE
        controls.removeAllViews()
        for ((key, title) in listOf("ISO" to "ISO", "S" to "SPEED", "EV" to "EV",
                "MF" to "FOCUS", "WB" to "WB")) {
            if (key !in settings.modes) continue
            controls.addView(button("") {
                if (shooting || session == null) return@button
                mode = if (mode == key) "" else key
                slider.contentDescription = title
                slider.progress = settings.position(key)
                slider.visibility = if (mode.isEmpty()) View.GONE else View.VISIBLE
                showSettings()
            }.apply {
                tag = key to title
                if (Build.VERSION.SDK_INT >= 26) setAutoSizeTextTypeUniformWithConfiguration(
                    9, 13, 1, android.util.TypedValue.COMPLEX_UNIT_SP)
            }, LinearLayout.LayoutParams(0, -1, 1f))
        }
        controls.visibility = if (controls.childCount > 0) View.VISIBLE else View.GONE
    }

    private fun showSettings() {
        for (i in 0 until controls.childCount) {
            val item = controls.getChildAt(i) as Button
            val (key, label) = item.tag as Pair<*, *>
            if (key !is String || label !is String) continue
            val text = "$label\n${settings.reading(key)}"
            item.isSelected = key == mode
            if (item.text.toString() == text && item.currentTextColor ==
                (if (item.isSelected) accent else Color.WHITE)) continue
            item.setTextColor(if (item.isSelected) accent else Color.WHITE)
            item.text = android.text.SpannableString(text).apply {
                setSpan(android.text.style.RelativeSizeSpan(.8f), 0, label.length, 0)
                if (!item.isSelected) setSpan(android.text.style.ForegroundColorSpan(
                    0xffaaaaaf.toInt()), 0, label.length, 0)
            }
        }
    }

    private fun fitPreview() {
        val size = previewSize ?: return
        if (frame.width == 0 || frame.height == 0) return
        val w = if (rotation % 180 == 0) size.width else size.height
        val h = if (rotation % 180 == 0) size.height else size.width
        val scale = min(frame.width.toDouble() / w, frame.height.toDouble() / h)
        val width = (w * scale).toInt()
        val height = (h * scale).toInt()
        if (preview.layoutParams.width != width || preview.layoutParams.height != height) {
            preview.layoutParams = FrameLayout.LayoutParams(width, height, Gravity.CENTER)
            guides.layoutParams = FrameLayout.LayoutParams(width, height, Gravity.CENTER)
        }
    }

    private fun openCamera() {
        if (!active || opening || isFinishing || !preview.holder.surface.isValid ||
            checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) return
        opening = true
        val token = ++generation
        main.postDelayed(timeout, 12000)
        try {
            val cameras = manager.cameraIdList.map { it to manager.getCameraCharacteristics(it) }
                .filter { it.second[C.REQUEST_AVAILABLE_CAPABILITIES]?.contains(
                    C.REQUEST_AVAILABLE_CAPABILITIES_BACKWARD_COMPATIBLE) == true }
            val (id, info) = cameras.firstOrNull { it.second[C.LENS_FACING] == facing } ?: cameras.first()
            facing = info[C.LENS_FACING] ?: C.LENS_FACING_BACK
            lens.visibility = if (cameras.any { it.second[C.LENS_FACING] != facing &&
                it.second[C.LENS_FACING] in listOf(C.LENS_FACING_FRONT, C.LENS_FACING_BACK) })
                View.VISIBLE else View.INVISIBLE
            settings = CameraSettings(info)
            enableTapFocus(info)
            if (!basic) configureControls()
            val map = info[C.SCALER_STREAM_CONFIGURATION_MAP]!!
            val rawSize = if (Build.VERSION.SDK_INT >= 29 &&
                info[C.REQUEST_AVAILABLE_CAPABILITIES]?.contains(C.REQUEST_AVAILABLE_CAPABILITIES_RAW) == true)
                map.getOutputSizes(ImageFormat.RAW_SENSOR)?.maxByOrNull { it.width.toLong()*it.height }
                else null
            val jpeg = map.getOutputSizes(ImageFormat.JPEG).maxBy { it.width.toLong() * it.height }
            configureTools(rawSize != null, jpeg)
            val sizes = map.getOutputSizes(SurfaceHolder::class.java).toList()
            val options = sizes.filter { it.width <= 1920 && it.height <= 1080 }.ifEmpty { sizes }
            fun ratio(size: Size) = size.width.toDouble() / size.height
            val size = options.minWith(compareBy<Size> { abs(ratio(it) - ratio(jpeg)) }
                .thenByDescending { it.width })
            val display = windowManager.defaultDisplay.rotation * 90
            val sign = if (facing == C.LENS_FACING_FRONT) 1 else -1
            rotation = ((info[C.SENSOR_ORIENTATION] ?: 0) + sign * display + 360) % 360
            previewSize = size
            fitPreview()
            preview.holder.setFixedSize(size.width, size.height)
            reader = ImageReader.newInstance(jpeg.width, jpeg.height, ImageFormat.JPEG, 2).apply {
                setOnImageAvailableListener({ source ->
                    if (generation == token && shooting) save(source, token)
                }, main)
            }
            if (rawEnabled && rawSize != null) {
                val output = ImageReader.newInstance(rawSize.width,rawSize.height,ImageFormat.RAW_SENSOR,2)
                raw = RawShot(contentResolver,info,rotation,output) { ok ->
                    if (token == generation) {
                        if (!ok) Toast.makeText(this, R.string.raw_failed, Toast.LENGTH_LONG).show()
                        rawDone = true
                        deliver()
                    }
                }
            }
            manager.openCamera(id, object : CameraDevice.StateCallback() {
                override fun onOpened(camera: CameraDevice) {
                    if (generation != token) { camera.close(); return }
                    device = camera
                    try {
                        camera.createCaptureSession(listOfNotNull(preview.holder.surface, reader!!.surface, raw?.reader?.surface),
                            object : CameraCaptureSession.StateCallback() {
                                override fun onConfigured(s: CameraCaptureSession) {
                                    if (generation != token) { s.close(); return }
                                    session = s
                                    main.removeCallbacks(timeout)
                                    guides.refresh(true)
                                    shutter.alpha = 1f
                                    shutter.isEnabled = true
                                    repeatPreview(triggerFocus = settings.needsFocusTrigger)
                                }
                                override fun onConfigureFailed(s: CameraCaptureSession) {
                                    if (generation == token) recoverSession()
                                }
                            }, main)
                    } catch (_: Exception) { recoverSession() }
                }
                override fun onDisconnected(camera: CameraDevice) {
                    camera.close()
                    if (generation == token) fail()
                }
                override fun onError(camera: CameraDevice, error: Int) = onDisconnected(camera)
            }, main)
        } catch (_: Exception) { fail() }
    }

    private fun recoverSession() {
        if (!rawEnabled) { fail(); return }
        rawEnabled = false
        Toast.makeText(this, R.string.raw_failed, Toast.LENGTH_LONG).show()
        closeCamera()
        openCamera()
    }

    private val metering = object : CameraCaptureSession.CaptureCallback() {
        override fun onCaptureCompleted(s: CameraCaptureSession, request: CaptureRequest, result: TotalCaptureResult) {
            if (s != session || basic) return
            settings.meter(result[CaptureResult.SENSOR_SENSITIVITY],
                result[CaptureResult.SENSOR_EXPOSURE_TIME], result[CaptureResult.LENS_FOCUS_DISTANCE], result[CaptureResult.COLOR_CORRECTION_TRANSFORM])
            val now = SystemClock.elapsedRealtime()
            if (now - lastReading >= 300) {
                lastReading = now
                showSettings()
            }
        }
    }

    private fun enableTapFocus(info: C) {
        val sensor = info[C.SENSOR_INFO_ACTIVE_ARRAY_SIZE] ?: return
        if (!settings.canTriggerFocus) return
        val supportsRegion = (info[C.CONTROL_MAX_REGIONS_AF] ?: 0) > 0
        preview.setOnTouchListener { view, event ->
            if (event.action == MotionEvent.ACTION_UP && !shooting && settings.autofocusEnabled && session != null) {
                view.performClick()
                val u = event.x / view.width
                val x = if (facing == C.LENS_FACING_FRONT) 1f - u else u
                val y = event.y / view.height
                val (sx, sy) = when (rotation) {
                    90 -> y to 1f - x
                    180 -> 1f - x to 1f - y
                    270 -> 1f - y to x
                    else -> x to y
                }
                val size = (min(sensor.width(), sensor.height()) / 8).coerceAtLeast(1)
                val left = (sensor.left + sx * sensor.width() - size / 2).toInt()
                    .coerceIn(sensor.left, sensor.right - size)
                val top = (sensor.top + sy * sensor.height() - size / 2).toInt()
                    .coerceIn(sensor.top, sensor.bottom - size)
                focusRegion = if (supportsRegion) MeteringRectangle(left, top, size, size, 1000) else null
                focusMarker.x = view.x + (if (supportsRegion) event.x else view.width / 2f) - dp(26)
                focusMarker.y = view.y + (if (supportsRegion) event.y else view.height / 2f) - dp(26)
                focusMarker.visibility = View.VISIBLE
                main.removeCallbacks(restoreFocus)
                repeatPreview(triggerFocus = true)
                main.postDelayed(restoreFocus, 3000)
            }
            true
        }
    }

    private fun applyFocus(request: CaptureRequest.Builder) {
        if (!settings.autofocusEnabled) return
        focusRegion?.let {
            request.set(CaptureRequest.CONTROL_AF_MODE, CaptureRequest.CONTROL_AF_MODE_AUTO)
            request.set(CaptureRequest.CONTROL_AF_REGIONS, arrayOf(it))
        }
    }

    private fun repeatPreview(triggerFocus: Boolean = false) {
        val camera = device ?: return
        try {
            val request = camera.createCaptureRequest(CameraDevice.TEMPLATE_PREVIEW)
            request.addTarget(preview.holder.surface)
            settings.applyTo(request)
            applyFocus(request)
            session?.setRepeatingRequest(request.build(), metering, main)
            if (triggerFocus && settings.autofocusEnabled) {
                request.set(CaptureRequest.CONTROL_AF_TRIGGER, CaptureRequest.CONTROL_AF_TRIGGER_CANCEL)
                session?.capture(request.build(), null, main)
                request.set(CaptureRequest.CONTROL_AF_TRIGGER, CaptureRequest.CONTROL_AF_TRIGGER_START)
                session?.capture(request.build(), null, main)
            }
            if (!basic) showSettings()
        } catch (_: Exception) {
            if (triggerFocus) {
                focusRegion = null
                repeatPreview()
            } else fail()
        }
    }

    private fun capture() {
        val camera = device ?: return
        val current = session ?: return
        if (shooting) return
        rawDone = raw == null
        shooting = true
        shutter.isEnabled = false
        shutter.alpha = .45f
        main.postDelayed(timeout, 15000)
        try {
            val request = camera.createCaptureRequest(CameraDevice.TEMPLATE_STILL_CAPTURE)
            request.addTarget(reader!!.surface)
            raw?.let { request.addTarget(it.reader.surface) }
            settings.applyTo(request)
            applyFocus(request)
            request.set(CaptureRequest.JPEG_ORIENTATION, rotation)
            request.set(CaptureRequest.JPEG_QUALITY, 96.toByte())
            current.capture(request.build(), object : CameraCaptureSession.CaptureCallback() {
                override fun onCaptureCompleted(s: CameraCaptureSession, request: CaptureRequest, result: TotalCaptureResult) {
                    if (s == session) raw?.metadata(result)
                }
                override fun onCaptureFailed(s: CameraCaptureSession, r: CaptureRequest, failure: CaptureFailure) {
                    if (s == session) fail()
                }
            }, main)
        } catch (_: Exception) { fail() }
    }

    private fun deliver() {
        val photo = savedPhoto ?: return
        if (!rawDone || isFinishing) return
        savedPhoto = null
        main.removeCallbacks(timeout)
        setResult(RESULT_OK, Intent().putExtra("path", photo.absolutePath))
        finish()
    }

    private fun save(source: ImageReader, token: Int) {
        val bytes = try {
            source.acquireNextImage()?.use {
                val buffer = it.planes[0].buffer
                ByteArray(buffer.remaining()).also { data -> buffer.get(data) }
            } ?: return
        } catch (_: Exception) { fail(); return }
        thread(name = "FremCameraSave") {
            val file = File(cacheDir, "Frem_${System.currentTimeMillis()}.jpg")
            val saved = runCatching { file.writeBytes(bytes) }.isSuccess
            main.post {
                if (token != generation || isFinishing || !saved) {
                    file.delete()
                    if (!saved && token == generation) fail()
                } else {
                    savedPhoto = file
                    deliver()
                }
            }
        }
    }
}
