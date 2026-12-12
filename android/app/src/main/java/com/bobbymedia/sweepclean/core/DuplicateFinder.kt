package com.bobbymedia.sweepclean.core

import java.io.File

/**
 * Exact duplicate finder: group by size -> partial hash (head + tail) -> full SHA-256.
 * Only files that survive every stage are reported, so groups are byte-identical.
 */
object DuplicateFinder {
    fun find(
        entries: List<FileEntry>,
        minSize: Long = 1,
        partialHasher: (FileEntry) -> String? = { Hashing.partialHash(File(it.path)) },
        fullHasher: (FileEntry) -> String? = { Hashing.sha256(File(it.path)) },
        onProgress: (done: Int, total: Int) -> Unit = { _, _ -> },
    ): List<DuplicateGroup> {
        val sizeGroups = entries
            .filter { !it.isDirectory && it.size >= minSize }
            .distinctBy { it.path }
            .groupBy { it.size }
            .filterValues { it.size > 1 }
        val total = sizeGroups.values.sumOf { it.size }
        var done = 0
        val result = mutableListOf<DuplicateGroup>()
        for ((size, sameSize) in sizeGroups) {
            val partialGroups = sameSize.groupBy { partialHasher(it) }
            done += sameSize.size
            onProgress(done, total)
            for ((partial, candidates) in partialGroups) {
                if (partial == null || candidates.size < 2) continue
                val fullGroups = candidates.groupBy { fullHasher(it) }
                for ((hash, identical) in fullGroups) {
                    if (hash == null || identical.size < 2) continue
                    result += DuplicateGroup(hash, size, orderOriginalFirst(identical))
                }
            }
        }
        return result.sortedByDescending { it.reclaimable }
    }

    /** The copy to keep first: not in a "Sent"/copy-looking place, then oldest, then shortest path. */
    fun orderOriginalFirst(files: List<FileEntry>): List<FileEntry> =
        files.sortedWith(compareBy<FileEntry>({ copyPenalty(it.path) }, { it.lastModified }, { it.path.length }, { it.path }))

    fun copyPenalty(path: String): Int {
        val lower = path.lowercase()
        val name = lower.substringAfterLast('/')
        var penalty = 0
        if (lower.contains("/sent/")) penalty += 2
        if (Regex("""\(\d+\)""").containsMatchIn(name) || name.contains(" copy") || name.contains("-copy") || name.contains("_copy")) penalty += 1
        if (lower.contains("/.trash") || lower.contains("/recycle")) penalty += 3
        return penalty
    }

    /** Removes deleted paths from groups and drops groups that no longer have duplicates. */
    fun prune(groups: List<DuplicateGroup>, removed: Set<String>): List<DuplicateGroup> =
        groups.mapNotNull { g ->
            val left = g.files.filter { it.path !in removed }
            if (left.size < 2) null else g.copy(files = left)
        }
}
