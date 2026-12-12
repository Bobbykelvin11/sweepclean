package com.bobbymedia.sweepclean.core

/** One file (or empty folder) found by a scan. [uri] is set for MediaStore results. */
data class FileEntry(
    val path: String,
    val size: Long,
    val lastModified: Long,
    val uri: String? = null,
    val isDirectory: Boolean = false,
) {
    val name: String get() = path.trimEnd('/').substringAfterLast('/')
    val parent: String get() = path.trimEnd('/').substringBeforeLast('/', "")
    val category: Category get() = FileClassifier.category(path)
}

enum class Category(val label: String) {
    VIDEOS("Videos"),
    PHOTOS("Photos"),
    AUDIO("Audio"),
    APKS("APKs"),
    DOCUMENTS("Documents"),
    DOWNLOADS("Downloads"),
    OTHER("Other"),
}

enum class JunkKind(val label: String) {
    TEMP("Temp files"),
    LOG("Log files"),
    BACKUP("Backup files"),
    CACHE("Cache files"),
    THUMBNAILS("Thumbnail caches"),
    APK_LEFTOVER("Leftover APK installers"),
    EMPTY_FOLDER("Empty folders"),
}

data class JunkItem(val entry: FileEntry, val kind: JunkKind)

data class SocialItem(val entry: FileEntry, val source: String)

/** Exact duplicates: [files] are byte-identical; the first one is the copy we keep. */
data class DuplicateGroup(val hash: String, val size: Long, val files: List<FileEntry>) {
    val original: FileEntry get() = files.first()
    val extras: List<FileEntry> get() = files.drop(1)
    val reclaimable: Long get() = size * (files.size - 1)
}
