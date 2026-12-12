package com.bobbymedia.sweepclean.core

import org.junit.Assert.assertEquals
import org.junit.Test

class ByteFormatTest {
    @Test fun bytes() {
        assertEquals("0 B", ByteFormat.format(0))
        assertEquals("1023 B", ByteFormat.format(1023))
    }

    @Test fun kilobytesAndMegabytes() {
        assertEquals("1 KB", ByteFormat.format(1024))
        assertEquals("1.5 KB", ByteFormat.format(1536))
        assertEquals("25 MB", ByteFormat.format(25L * 1024 * 1024))
        assertEquals("100 MB", ByteFormat.format(100L * 1024 * 1024 + 300))
    }

    @Test fun gigabytesAndTerabytes() {
        assertEquals("1.5 GB", ByteFormat.format(1536L * 1024 * 1024))
        assertEquals("64 GB", ByteFormat.format(64L * 1024 * 1024 * 1024))
        assertEquals("2 TB", ByteFormat.format(2L * 1024 * 1024 * 1024 * 1024))
    }

    @Test fun negative() {
        assertEquals("-1 KB", ByteFormat.format(-1024))
    }
}
