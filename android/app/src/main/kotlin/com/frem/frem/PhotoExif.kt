package com.frem.frem

import androidx.exifinterface.media.ExifInterface

internal fun readPhotoExif(path: String): Map<String, Any?>? {
    val exif = ExifInterface(path)
    fun positive(tag: String) = exif.getAttributeDouble(tag, 0.0)
        .takeIf { it.isFinite() && it > 0 }
    val tags = mapOf(
        "iso" to positive(ExifInterface.TAG_PHOTOGRAPHIC_SENSITIVITY)?.toInt(),
        "aperture" to positive(ExifInterface.TAG_F_NUMBER),
        "lens" to exif.getAttribute(ExifInterface.TAG_LENS_MODEL),
        "make" to exif.getAttribute(ExifInterface.TAG_MAKE),
        "model" to exif.getAttribute(ExifInterface.TAG_MODEL),
        "focal" to positive(ExifInterface.TAG_FOCAL_LENGTH),
        "seconds" to positive(ExifInterface.TAG_EXPOSURE_TIME),
        "dpi" to positive(ExifInterface.TAG_X_RESOLUTION)
    )
    return tags.takeIf { it.values.any { value -> value != null } }
}
