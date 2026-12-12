package com.bobbymedia.sweepclean.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File
import kotlin.random.Random

class DuplicateFinderTest {
    @get:Rule val tmp = TemporaryFolder()

    private fun write(path: String, bytes: ByteArray, modified: Long = 1_000_000L): FileEntry {
        val f = File(tmp.root, path)
        f.parentFile!!.mkdirs()
        f.writeBytes(bytes)
        f.setLastModified(modified)
        return FileEntry(f.absolutePath, f.length(), f.lastModified())
    }

    @Test fun sha256KnownVector() {
        val e = write("abc.txt", "abc".toByteArray())
        assertEquals("ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad", Hashing.sha256(File(e.path)))
    }

    @Test fun findsExactDuplicatesAndKeepsOneOriginal() {
        val data = Random(1).nextBytes(300_000)
        val a = write("DCIM/a.mp4", data, 1_000_000L)
        val b = write("WhatsApp/Sent/a.mp4", data, 2_000_000L)
        val c = write("Download/a (1).mp4", data, 3_000_000L)
        val other = write("DCIM/other.mp4", Random(2).nextBytes(300_000))
        val groups = DuplicateFinder.find(listOf(c, b, a, other))
        assertEquals(1, groups.size)
        val g = groups[0]
        assertEquals(3, g.files.size)
        assertEquals(a.path, g.original.path)
        assertEquals(2, g.extras.size)
        assertEquals(600_000L, g.reclaimable)
    }

    @Test fun sameSizeDifferentContentIsNotDuplicate() {
        val x = Random(3).nextBytes(200_000)
        val y = x.copyOf().also { it[100_000] = (it[100_000] + 1).toByte() } // differs only in the middle
        val a = write("a.bin", x)
        val b = write("b.bin", y)
        assertNotEquals(Hashing.sha256(File(a.path)), Hashing.sha256(File(b.path)))
        // head + tail are identical, so the partial hash matches but the full hash must reject it
        assertEquals(Hashing.partialHash(File(a.path)), Hashing.partialHash(File(b.path)))
        assertTrue(DuplicateFinder.find(listOf(a, b)).isEmpty())
    }

    @Test fun uniqueSizesAreNeverHashed() {
        var hashed = 0
        val entries = (1..5).map { FileEntry("/x/$it", it * 10L, 0) }
        val groups = DuplicateFinder.find(entries, partialHasher = { hashed++; "p" }, fullHasher = { hashed++; "f" })
        assertTrue(groups.isEmpty())
        assertEquals(0, hashed)
    }

    @Test fun groupsSortedByReclaimableAndMinSize() {
        val small = Random(4).nextBytes(10)
        val big = Random(5).nextBytes(50_000)
        val s1 = write("s1", small); val s2 = write("s2", small)
        val b1 = write("b1", big); val b2 = write("b2", big); val b3 = write("b3", big)
        val all = DuplicateFinder.find(listOf(s1, s2, b1, b2, b3))
        assertEquals(2, all.size)
        assertEquals(50_000L * 2, all[0].reclaimable)
        val filtered = DuplicateFinder.find(listOf(s1, s2, b1, b2, b3), minSize = 1024)
        assertEquals(1, filtered.size)
    }

    @Test fun unreadableFilesAreSkipped() {
        val ghost1 = FileEntry(File(tmp.root, "missing1").absolutePath, 100, 0)
        val ghost2 = FileEntry(File(tmp.root, "missing2").absolutePath, 100, 0)
        assertTrue(DuplicateFinder.find(listOf(ghost1, ghost2)).isEmpty())
    }

    @Test fun pruneDropsSolvedGroups() {
        val data = Random(6).nextBytes(5_000)
        val a = write("p/a", data); val b = write("p/b", data); val c = write("p/c", data)
        val groups = DuplicateFinder.find(listOf(a, b, c))
        assertEquals(1, DuplicateFinder.prune(groups, setOf(b.path)).size)
        assertTrue(DuplicateFinder.prune(groups, setOf(b.path, c.path)).isEmpty())
    }

    @Test fun copyPenaltyPrefersOriginalNames() {
        assertEquals(0, DuplicateFinder.copyPenalty("/sd/DCIM/IMG_1.jpg"))
        assertTrue(DuplicateFinder.copyPenalty("/sd/Download/IMG_1 (2).jpg") > 0)
        assertTrue(DuplicateFinder.copyPenalty("/sd/WhatsApp/Media/WhatsApp Images/Sent/IMG.jpg") > 0)
        assertNotNull(DuplicateFinder.orderOriginalFirst(listOf(FileEntry("/b", 1, 5), FileEntry("/a", 1, 5))).first())
    }
}
