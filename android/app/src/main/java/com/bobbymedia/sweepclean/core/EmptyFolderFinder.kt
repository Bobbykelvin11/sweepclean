package com.bobbymedia.sweepclean.core

import java.io.File

object EmptyFolderFinder {
    /**
     * Folders under [root] that contain no files at any depth. Listed deepest-first, so deleting them
     * in order with File.delete() (which only removes empty folders) is always safe. [root] itself is
     * never included.
     */
    fun find(root: File, isProtected: (String) -> Boolean = FileClassifier::isProtected): List<File> {
        val result = mutableListOf<File>()
        val start = try { root.canonicalFile } catch (e: Exception) { root }
        fun visit(dir: File, depth: Int): Boolean {
            if (depth > 64) return false
            val children = dir.listFiles() ?: return false
            var empty = true
            for (child in children) {
                if (child.isDirectory && !isSymlink(dir, child)) {
                    if (isProtected(child.absolutePath)) {
                        empty = false
                    } else if (!visit(child, depth + 1)) {
                        empty = false
                    }
                } else {
                    empty = false
                }
            }
            if (empty && dir != start) result += dir
            return empty
        }
        visit(start, 0)
        return result
    }

    private fun isSymlink(parent: File, file: File): Boolean = try {
        file.canonicalPath != File(parent.canonicalPath, file.name).path
    } catch (e: Exception) {
        true
    }
}
