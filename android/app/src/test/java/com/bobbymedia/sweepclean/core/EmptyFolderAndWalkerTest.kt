package com.bobbymedia.sweepclean.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File

class EmptyFolderAndWalkerTest {
    @get:Rule val tmp = TemporaryFolder()

    private fun dir(p: String) = File(tmp.root, p).apply { mkdirs() }
    private fun file(p: String, size: Int = 10) = File(tmp.root, p).apply { parentFile!!.mkdirs(); writeBytes(ByteArray(size)) }

    @Test fun findsNestedEmptyFoldersDeepestFirst() {
        dir("a/b/c")
        dir("empty")
        file("full/x.txt")
        dir("full/sub")
        val found = EmptyFolderFinder.find(tmp.root).map { it.relativeTo(tmp.root.canonicalFile).path }
        assertTrue("a/b/c" in found)
        assertTrue("a/b" in found)
        assertTrue("a" in found)
        assertTrue("empty" in found)
        assertTrue("full/sub" in found)
        assertFalse("full" in found)
        assertTrue(found.indexOf("a/b/c") < found.indexOf("a/b"))
        assertTrue(found.indexOf("a/b") < found.indexOf("a"))
    }

    @Test fun folderWithHiddenFileIsNotEmpty() {
        file("media/.nomedia", 0)
        assertTrue(EmptyFolderFinder.find(tmp.root).isEmpty())
    }

    @Test fun rootIsNeverReported() {
        assertTrue(EmptyFolderFinder.find(tmp.root).isEmpty())
    }

    @Test fun deletingInOrderRemovesAll() {
        dir("x/y/z")
        val found = EmptyFolderFinder.find(tmp.root)
        found.forEach { assertTrue(it.delete()) }
        assertFalse(File(tmp.root, "x").exists())
    }

    @Test fun protectedFoldersAreSkipped() {
        dir("Android/data/com.app/cache")
        val found = EmptyFolderFinder.find(tmp.root) { it.contains("/Android/data") }
        assertTrue(found.none { it.path.contains("Android/data") })
        // Android itself holds a protected child, so it isn't reported as empty either
        assertTrue(found.none { it.name == "Android" })
    }

    @Test fun walkerListsFilesAndSkipsProtected() {
        file("DCIM/Camera/a.jpg", 100)
        file("Download/b.zip", 200)
        file("Android/data/com.app/secret.db", 300)
        dir("Empty/Inner")
        val result = FileWalker(tmp.root) { it.contains("/Android/data") }.walk()
        val names = result.files.map { it.name }.toSet()
        assertEquals(setOf("a.jpg", "b.zip"), names)
        assertEquals(300L, result.files.sumOf { it.size })
        assertTrue(result.emptyFolders.all { it.isDirectory })
        assertEquals(2, result.emptyFolders.size)
    }

    @Test fun analyzerBuildsTotalsAndLists() {
        val sd = "/storage/emulated/0"
        val files = listOf(
            FileEntry("$sd/DCIM/v.mp4", 30L * 1024 * 1024, 0),
            FileEntry("$sd/DCIM/p.jpg", 2L * 1024 * 1024, 0),
            FileEntry("$sd/Download/old.apk", 5L * 1024 * 1024, 0),
            FileEntry("$sd/x/a.tmp", 1024, 0),
            FileEntry("$sd/Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Video/f.mp4", 40L * 1024 * 1024, 0),
        )
        val totals = ScanAnalyzer.categoryTotals(files)
        assertEquals(70L * 1024 * 1024, totals[Category.VIDEOS])
        assertEquals(5L * 1024 * 1024, totals[Category.APKS])
        val large = ScanAnalyzer.largeFiles(files)
        assertEquals(2, large.size)
        assertEquals(40L * 1024 * 1024, large[0].size)
        val junk = ScanAnalyzer.junk(files, listOf(FileEntry("$sd/EmptyDir", 0, 0, isDirectory = true)))
        assertEquals(setOf(JunkKind.APK_LEFTOVER, JunkKind.TEMP, JunkKind.EMPTY_FOLDER), junk.map { it.kind }.toSet())
        val social = ScanAnalyzer.social(files)
        assertEquals(listOf("WhatsApp", "Downloads"), social.map { it.source })
    }
}
