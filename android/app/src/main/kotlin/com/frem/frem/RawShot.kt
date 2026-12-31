package com.frem.frem

import android.content.ContentResolver
import android.content.ContentValues
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.DngCreator
import android.hardware.camera2.TotalCaptureResult
import android.media.Image
import android.media.ImageReader
import android.media.ExifInterface
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import kotlin.concurrent.thread

/** Camera2 delivers the sensor frame and metadata independently, in either order. */
internal class RawShot(
    private val resolver: ContentResolver,
    private val info: CameraCharacteristics,
    private val orientation: Int,
    val reader: ImageReader,
    private val finish: (Boolean) -> Unit
) {
    private var image: Image? = null
    private var result: TotalCaptureResult? = null
    private var writing = false
    private var closed = false

    init {
        reader.setOnImageAvailableListener({ source ->
            if (!closed && !writing) {
                image?.close()
                image = source.acquireLatestImage()
                pair()
            }
        }, Handler(Looper.getMainLooper()))
    }

    fun metadata(value: TotalCaptureResult) {
        result = value
        pair()
    }

    fun close() {
        closed = true
        if (!writing) {
            image?.close()
            reader.close()
        }
    }

    private fun pair() {
        val frame = image ?: return
        val meta = result ?: return
        if (closed || writing) return
        if (meta[TotalCaptureResult.SENSOR_TIMESTAMP] != frame.timestamp) {
            finish(false)
            return
        }
        writing = true
        image = null
        thread(name = "FremDng") {
            val ok = frame.use { runCatching { write(frame, meta) }.isSuccess }
            Handler(Looper.getMainLooper()).post {
                writing = false
                if (closed) reader.close() else finish(ok)
            }
        }
    }

    private fun write(frame: Image, meta: TotalCaptureResult) {
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, "Frem_${System.currentTimeMillis()}.dng")
            put(MediaStore.Images.Media.MIME_TYPE, "image/x-adobe-dng")
            put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/Frem")
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        val uri = checkNotNull(resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values))
        try {
            DngCreator(info, meta).use { creator ->
                creator.setOrientation(when (orientation) {
                    90 -> ExifInterface.ORIENTATION_ROTATE_90
                    180 -> ExifInterface.ORIENTATION_ROTATE_180
                    270 -> ExifInterface.ORIENTATION_ROTATE_270
                    else -> ExifInterface.ORIENTATION_NORMAL
                })
                checkNotNull(resolver.openOutputStream(uri)).use { creator.writeImage(it, frame) }
            }
            values.clear()
            values.put(MediaStore.Images.Media.IS_PENDING, 0)
            check(resolver.update(uri, values, null, null) == 1)
        } catch (failure: Exception) {
            resolver.delete(uri, null, null)
            throw failure
        }
    }
}
