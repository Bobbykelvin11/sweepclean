package com.bobbymedia.sweepclean.core

import java.util.Locale

/** Human-readable sizes using 1024-based units (what Android's Files app shows). */
object ByteFormat {
    private val units = arrayOf("KB", "MB", "GB", "TB", "PB")

    fun format(bytes: Long): String {
        if (bytes < 0) return "-" + format(-bytes)
        if (bytes < 1024) return "$bytes B"
        var value = bytes / 1024.0
        var index = 0
        while (value >= 1024.0 && index < units.size - 1) {
            value /= 1024.0
            index++
        }
        val pattern = if (value >= 100 || value == Math.floor(value)) "%.0f %s" else "%.1f %s"
        return String.format(Locale.US, pattern, value, units[index])
    }
}
