package com.frem.frem

import android.app.ActivityManager
import android.content.ContentResolver
import android.content.ContentUris
import android.content.Intent
import android.graphics.Bitmap
import android.os.Build
import android.os.Bundle
import android.provider.MediaStore.Images.Media
import android.util.Size
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {
    private val cameraRequest = 4832
    private var camera: MethodChannel? = null
    private var pendingCapture: MethodChannel.Result? = null

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != cameraRequest) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pendingCapture ?: return
        pendingCapture = null
        val error = data?.getStringExtra("error")
        if (error != null) result.error(error, null, null)
        else result.success(if (resultCode == RESULT_OK) data?.getStringExtra("path") else null)
    }

    private var gallery: MethodChannel? = null
    private var exports: ExportChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "com.frem.frem/updates").setMethodCallHandler { call, result ->
            val version = call.arguments as? String
            if (call.method != "download" || version == null ||
                !Regex("[0-9]+[.][0-9]+[.][0-9]+(-beta[.][0-9]+)?").matches(version)) {
                result.notImplemented()
            } else {
                val uri = android.net.Uri.parse("https://github.com/10969ipan/frem-apps/releases/download/v$version/frem-apps.apk")
                try {
                    startActivity(Intent(Intent.ACTION_VIEW, uri))
                    result.success(true)
                } catch (_: android.content.ActivityNotFoundException) {
                    result.success(false)
                }
            }
        }
        camera = MethodChannel(messenger, "com.frem.frem/camera").apply {
            setMethodCallHandler { call, result ->
                when {
                    call.method != "capture" -> result.notImplemented()
                    pendingCapture != null -> result.error("busy", null, null)
                    else -> {
                        pendingCapture = result
                        try {
                            val intent = Intent(this@MainActivity, CameraActivity::class.java)
                                .putExtra("basic", call.argument<Boolean>("basic") == true)
                            startActivityForResult(intent, cameraRequest)
                        } catch (_: RuntimeException) {
                            pendingCapture = null
                            result.error("unavailable", null, null)
                        }
                    }
                }
            }
        }
        exports = ExportChannel(applicationContext, messenger)
        val resolver = applicationContext.contentResolver
        val activityManager = getSystemService(ActivityManager::class.java)
        val memory = ActivityManager.MemoryInfo().also { activityManager.getMemoryInfo(it) }
        val lowRam = activityManager.isLowRamDevice ||
            memory.totalMem <= 3L * 1024 * 1024 * 1024 || activityManager.memoryClass <= 128
        gallery = MethodChannel(
            messenger, "com.frem.frem/gallery",
            io.flutter.plugin.common.StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue()
        ).apply {
            setMethodCallHandler { call, result ->
                if (call.method == "openGallery") {
                    runOnUiThread {
                        val intents = listOf(
                            Intent.makeMainSelectorActivity(Intent.ACTION_MAIN, Intent.CATEGORY_APP_GALLERY),
                            Intent(Intent.ACTION_VIEW, Media.EXTERNAL_CONTENT_URI),
                            Intent(Intent.ACTION_VIEW).setType("image/*")
                        )
                        result.success(intents.any { intent ->
                            try {
                                startActivity(intent)
                                true
                            } catch (_: android.content.ActivityNotFoundException) {
                                false
                            } catch (_: SecurityException) {
                                false
                            }
                        })
                    }
                    return@setMethodCallHandler
                }
                try {
                    when (call.method) {
                        "exif" -> result.success(readPhotoExif(call.argument<String>("path")!!))
                        "performance" -> {
                            val power = getSystemService(android.os.PowerManager::class.java)
                            val ram = ActivityManager.MemoryInfo().also { activityManager.getMemoryInfo(it) }
                            result.success(mapOf(
                                "lowMemory" to ram.lowMemory,
                                "powerSave" to power.isPowerSaveMode,
                                "thermal" to if (Build.VERSION.SDK_INT >= 29) power.currentThermalStatus else 0
                            ))
                        }
                        "capabilities" -> result.success(mapOf(
                            "lowRam" to lowRam, "mediaStore" to (Build.VERSION.SDK_INT >= 29)
                        ))
                        "cover" -> result.success(resolver.cover(call.argument<String>("bucket")!!))
                        "thumbnail" -> result.success(resolver.thumbnail(
                            call.argument<String>("id")!!.toLong(), call.argument<Int>("size")!!
                        ))
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    // Dart can retry via photo_manager for unsupported providers and formats.
                    result.error("gallery_unavailable", "MediaStore request failed", null)
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        camera?.setMethodCallHandler(null)
        camera = null
        pendingCapture = null
        exports?.close()
        exports = null
        gallery?.setMethodCallHandler(null)
        gallery = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}

private fun ContentResolver.cover(bucket: String): Map<String, Any>? {
    if (Build.VERSION.SDK_INT < 29) return null
    val args = Bundle().apply {
        putString(ContentResolver.QUERY_ARG_SQL_SELECTION,
            "${Media.BUCKET_ID} = ? AND ${Media.SIZE} > 0 AND ${Media.IS_PENDING} = 0")
        putStringArray(ContentResolver.QUERY_ARG_SQL_SELECTION_ARGS, arrayOf(bucket))
        putString(ContentResolver.QUERY_ARG_SQL_SORT_ORDER, "${Media.DATE_TAKEN} DESC, ${Media._ID} DESC")
        putInt(ContentResolver.QUERY_ARG_LIMIT, 1)
    }
    val columns = arrayOf(Media._ID, Media.WIDTH, Media.HEIGHT, Media.DISPLAY_NAME, Media.DATE_MODIFIED)
    return query(Media.EXTERNAL_CONTENT_URI, columns, args, null)?.use {
        if (!it.moveToFirst()) null else mapOf(
            "id" to it.getString(0), "width" to it.getInt(1), "height" to it.getInt(2),
            "title" to (it.getString(3) ?: ""), "modified" to it.getLong(4)
        )
    }
}

private fun ContentResolver.thumbnail(id: Long, size: Int): ByteArray? {
    if (Build.VERSION.SDK_INT < 29 || size !in 1..1024) return null
    val uri = ContentUris.withAppendedId(Media.EXTERNAL_CONTENT_URI, id)
    val bitmap = loadThumbnail(uri, Size(size, size), null)
    return try {
        val output = ByteArrayOutputStream()
        val format = if (bitmap.hasAlpha()) Bitmap.CompressFormat.PNG else Bitmap.CompressFormat.JPEG
        if (bitmap.compress(format, 75, output)) output.toByteArray() else null
    } finally {
        bitmap.recycle()
    }
}
