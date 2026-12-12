package com.bobbymedia.sweepclean.core

/** Turns a raw file list into the dashboard numbers and the per-tool lists. */
object ScanAnalyzer {
    fun categoryTotals(files: List<FileEntry>): Map<Category, Long> {
        val totals = Category.entries.associateWith { 0L }.toMutableMap()
        for (f in files) if (!f.isDirectory) totals[f.category] = totals.getValue(f.category) + f.size
        return totals
    }

    fun largeFiles(files: List<FileEntry>, threshold: Long = FileClassifier.LARGE_FILE_BYTES): List<FileEntry> =
        files.filter { !it.isDirectory && it.size >= threshold }.sortedByDescending { it.size }

    fun junk(files: List<FileEntry>, emptyFolders: List<FileEntry>): List<JunkItem> {
        val items = files.mapNotNull { f -> FileClassifier.junkKind(f.path)?.let { JunkItem(f, it) } }
        return items.sortedByDescending { it.entry.size } + emptyFolders.map { JunkItem(it, JunkKind.EMPTY_FOLDER) }
    }

    fun social(files: List<FileEntry>): List<SocialItem> =
        files.mapNotNull { f -> FileClassifier.socialSource(f.path)?.let { SocialItem(f, it) } }
            .filter { it.entry.size > 0 }
            .sortedByDescending { it.entry.size }
}
