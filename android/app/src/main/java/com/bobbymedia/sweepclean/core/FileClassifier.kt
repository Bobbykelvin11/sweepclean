package com.bobbymedia.sweepclean.core

/** Pure, path-based rules: categories, junk detection, social sources and protected paths. */
object FileClassifier {
    const val LARGE_FILE_BYTES: Long = 25L * 1024 * 1024

    private val videoExt = setOf("mp4", "mkv", "mov", "avi", "3gp", "3gpp", "webm", "m4v", "ts", "flv", "wmv", "mpg", "mpeg")
    private val photoExt = setOf("jpg", "jpeg", "png", "gif", "webp", "heic", "heif", "bmp", "dng", "raw", "tif", "tiff")
    private val audioExt = setOf("mp3", "m4a", "aac", "wav", "ogg", "opus", "flac", "amr", "wma", "mid", "midi")
    private val apkExt = setOf("apk", "xapk", "apks", "apkm")
    private val docExt = setOf(
        "pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "txt", "rtf", "csv", "odt", "ods", "odp",
        "epub", "zip", "rar", "7z", "tar", "gz", "json", "xml", "html", "md",
    )
    private val tempExt = setOf("tmp", "temp", "part", "crdownload", "partial", "dmp")
    private val backupExt = setOf("bak", "old", "orig")

    /** Folders we never scan or delete in, even with All files access. */
    private val protectedPrefixes = listOf(
        "/system", "/proc", "/dev", "/sys", "/vendor", "/apex", "/product", "/odm", "/data", "/mnt/secure",
        "/root", "/sbin", "/config", "/acct", "/metadata", "/cache", "/oem",
    )
    private val protectedSegments = listOf("/android/data", "/android/obb", "/android/media/com.android.")

    fun extension(name: String): String {
        val base = name.substringAfterLast('/')
        val dot = base.lastIndexOf('.')
        return if (dot <= 0 || dot == base.length - 1) "" else base.substring(dot + 1).lowercase()
    }

    fun category(path: String): Category {
        val ext = extension(path)
        return when {
            ext in videoExt -> Category.VIDEOS
            ext in photoExt -> Category.PHOTOS
            ext in audioExt -> Category.AUDIO
            ext in apkExt -> Category.APKS
            ext in docExt -> Category.DOCUMENTS
            isInDownloads(path) -> Category.DOWNLOADS
            else -> Category.OTHER
        }
    }

    fun isInDownloads(path: String): Boolean {
        val p = path.lowercase()
        return p.contains("/download/") || p.contains("/downloads/")
    }

    /** Returns the junk kind for a file, or null if it's a normal file. */
    fun junkKind(path: String): JunkKind? {
        val lower = path.lowercase()
        val name = lower.substringAfterLast('/')
        val ext = extension(name)
        return when {
            lower.contains("/.thumbnails/") || name == "thumbs.db" || name.startsWith(".thumbdata") || name == ".ds_store" -> JunkKind.THUMBNAILS
            ext in tempExt || name.endsWith("~") || name.startsWith("~$") -> JunkKind.TEMP
            ext == "log" || ext == "trace" -> JunkKind.LOG
            ext in backupExt -> JunkKind.BACKUP
            ext == "cache" || lower.contains("/.cache/") || lower.contains("/cache/") && !isMedia(ext) -> JunkKind.CACHE
            ext in apkExt -> JunkKind.APK_LEFTOVER
            else -> null
        }
    }

    private fun isMedia(ext: String) = ext in videoExt || ext in photoExt || ext in audioExt

    /** Social-media / downloads source for the quick filter, or null. */
    fun socialSource(path: String): String? {
        val p = path.lowercase()
        return when {
            p.contains("whatsapp") -> "WhatsApp"
            p.contains("telegram") -> "Telegram"
            p.contains("instagram") -> "Instagram"
            p.contains("messenger") || p.contains("facebook") -> "Facebook"
            p.contains("snapchat") -> "Snapchat"
            p.contains("tiktok") || p.contains("musically") -> "TikTok"
            p.contains("twitter") -> "X / Twitter"
            p.contains("capcut") -> "CapCut"
            isInDownloads(path) -> "Downloads"
            else -> null
        }
    }

    /** True for system areas and other apps' private folders that SweepClean must never touch. */
    fun isProtected(path: String): Boolean {
        if (path.isBlank()) return true
        val normalized = path.replace('\\', '/').lowercase().trimEnd('/') + "/"
        if (protectedPrefixes.any { normalized.startsWith("$it/") }) return true
        return protectedSegments.any { normalized.contains(it) }
    }
}
