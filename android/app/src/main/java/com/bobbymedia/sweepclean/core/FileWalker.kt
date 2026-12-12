package com.bobbymedia.sweepclean.core

import java.io.File

/** Walks shared storage once and returns every regular file plus empty folders. */
class FileWalker(
    private val root: File,
    private val isProtected: (String) -> Boolean = FileClassifier::isProtected,
) {
    data class Result(val files: List<FileEntry>, val emptyFolders: List<FileEntry>)

    fun walk(onProgress: (Int) -> Unit = {}, isCancelled: () -> Boolean = { false }): Result {
        val files = ArrayList<FileEntry>(4096)
        val stack = ArrayDeque<File>()
        stack.addLast(root)
        val seen = HashSet<String>()
        while (stack.isNotEmpty()) {
            if (isCancelled()) break
            val dir = stack.removeLast()
            val canonical = try { dir.canonicalPath } catch (e: Exception) { continue }
            if (!seen.add(canonical)) continue
            val children = dir.listFiles() ?: continue
            for (child in children) {
                val path = child.absolutePath
                if (isProtected(path)) continue
                if (child.isDirectory) {
                    stack.addLast(child)
                } else if (child.isFile) {
                    files += FileEntry(path, child.length(), child.lastModified())
                    if (files.size % 500 == 0) onProgress(files.size)
                }
            }
        }
        onProgress(files.size)
        val empty = EmptyFolderFinder.find(root, isProtected).map {
            FileEntry(it.absolutePath, 0, it.lastModified(), isDirectory = true)
        }
        return Result(files, empty)
    }
}
