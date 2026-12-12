package com.bobbymedia.sweepclean.data

import com.bobbymedia.sweepclean.core.FileClassifier
import com.bobbymedia.sweepclean.core.FileEntry
import java.io.File

/** Deletes reviewed items. Never touches protected paths; folders are only removed if empty. */
object Cleaner {
    data class Outcome(
        val deleted: List<FileEntry>,
        val failed: List<FileEntry>,
        /** Items that File.delete() couldn't remove but MediaStore can (asks the user once). */
        val needsMediaStore: List<FileEntry>,
    ) {
        val freedBytes: Long get() = deleted.sumOf { it.size }
    }

    fun delete(items: List<FileEntry>, onProgress: (done: Int, total: Int) -> Unit = { _, _ -> }): Outcome {
        val deleted = mutableListOf<FileEntry>()
        val failed = mutableListOf<FileEntry>()
        val viaMediaStore = mutableListOf<FileEntry>()
        // Files first, then folders deepest-first so emptied parents can go too.
        val ordered = items.filter { !it.isDirectory } + items.filter { it.isDirectory }.sortedByDescending { it.path.length }
        ordered.forEachIndexed { index, item ->
            if (FileClassifier.isProtected(item.path)) {
                failed += item
            } else {
                val file = File(item.path)
                val ok = if (item.isDirectory) {
                    file.isDirectory && (file.list()?.isEmpty() == true) && file.delete()
                } else {
                    !file.exists() || file.delete()
                }
                when {
                    ok -> deleted += item
                    item.uri != null && !item.isDirectory -> viaMediaStore += item
                    else -> failed += item
                }
            }
            onProgress(index + 1, ordered.size)
        }
        return Outcome(deleted, failed, viaMediaStore)
    }
}
