package com.bobbymedia.sweepclean.core

import java.io.File
import java.io.RandomAccessFile
import java.security.MessageDigest

object Hashing {
    const val PARTIAL_BYTES = 64 * 1024

    private fun hex(bytes: ByteArray): String = bytes.joinToString("") { "%02x".format(it) }

    /** SHA-256 of the whole file, or null if it can't be read. */
    fun sha256(file: File): String? = try {
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().buffered(256 * 1024).use { input ->
            val buffer = ByteArray(256 * 1024)
            while (true) {
                val read = input.read(buffer)
                if (read < 0) break
                digest.update(buffer, 0, read)
            }
        }
        hex(digest.digest())
    } catch (e: Exception) {
        null
    }

    /** Fast fingerprint: size + first and last [PARTIAL_BYTES]. Null if unreadable. */
    fun partialHash(file: File, chunk: Int = PARTIAL_BYTES): String? = try {
        val digest = MessageDigest.getInstance("SHA-256")
        RandomAccessFile(file, "r").use { raf ->
            val length = raf.length()
            digest.update(length.toString().toByteArray())
            val head = ByteArray(minOf(chunk.toLong(), length).toInt())
            raf.readFully(head)
            digest.update(head)
            if (length > chunk * 2L) {
                val tail = ByteArray(chunk)
                raf.seek(length - chunk)
                raf.readFully(tail)
                digest.update(tail)
            }
        }
        hex(digest.digest())
    } catch (e: Exception) {
        null
    }
}
