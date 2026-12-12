package com.bobbymedia.sweepclean.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class FileClassifierTest {
    private val sd = "/storage/emulated/0"

    @Test fun categories() {
        assertEquals(Category.VIDEOS, FileClassifier.category("$sd/DCIM/Camera/VID_1.MP4"))
        assertEquals(Category.PHOTOS, FileClassifier.category("$sd/DCIM/Camera/IMG_1.heic"))
        assertEquals(Category.AUDIO, FileClassifier.category("$sd/Music/song.opus"))
        assertEquals(Category.APKS, FileClassifier.category("$sd/Download/app.apk"))
        assertEquals(Category.DOCUMENTS, FileClassifier.category("$sd/Documents/cv.pdf"))
        assertEquals(Category.DOWNLOADS, FileClassifier.category("$sd/Download/setup.bin"))
        assertEquals(Category.OTHER, FileClassifier.category("$sd/random/blob"))
    }

    @Test fun extensionEdgeCases() {
        assertEquals("", FileClassifier.extension(".nomedia"))
        assertEquals("", FileClassifier.extension("README"))
        assertEquals("gz", FileClassifier.extension("a.tar.gz"))
        assertEquals("", FileClassifier.extension("trailingdot."))
    }

    @Test fun junkClassification() {
        assertEquals(JunkKind.TEMP, FileClassifier.junkKind("$sd/Download/movie.mp4.crdownload"))
        assertEquals(JunkKind.TEMP, FileClassifier.junkKind("$sd/Documents/~\$report.docx"))
        assertEquals(JunkKind.TEMP, FileClassifier.junkKind("$sd/x/session.tmp"))
        assertEquals(JunkKind.LOG, FileClassifier.junkKind("$sd/MIUI/debug_log/crash.log"))
        assertEquals(JunkKind.BACKUP, FileClassifier.junkKind("$sd/Documents/old.bak"))
        assertEquals(JunkKind.CACHE, FileClassifier.junkKind("$sd/Pictures/x.cache"))
        assertEquals(JunkKind.CACHE, FileClassifier.junkKind("$sd/SomeApp/.cache/blob.dat"))
        assertEquals(JunkKind.THUMBNAILS, FileClassifier.junkKind("$sd/DCIM/.thumbnails/123.jpg"))
        assertEquals(JunkKind.THUMBNAILS, FileClassifier.junkKind("$sd/DCIM/.thumbdata3--1967290299"))
        assertEquals(JunkKind.APK_LEFTOVER, FileClassifier.junkKind("$sd/Download/WhatsApp.apk"))
    }

    @Test fun normalFilesAreNotJunk() {
        assertNull(FileClassifier.junkKind("$sd/DCIM/Camera/IMG_2024.jpg"))
        assertNull(FileClassifier.junkKind("$sd/Movies/holiday.mp4"))
        assertNull(FileClassifier.junkKind("$sd/Documents/catalog.pdf"))
        // media inside a folder called "cache" is kept for the user to decide
        assertNull(FileClassifier.junkKind("$sd/Pictures/cache/photo.jpg"))
    }

    @Test fun protectedPaths() {
        assertTrue(FileClassifier.isProtected("/system/app/Settings.apk"))
        assertTrue(FileClassifier.isProtected("/proc/1/maps"))
        assertTrue(FileClassifier.isProtected("/data/data/com.whatsapp"))
        assertTrue(FileClassifier.isProtected("$sd/Android/data/com.whatsapp/cache"))
        assertTrue(FileClassifier.isProtected("$sd/Android/obb/com.game/main.obb"))
        assertTrue(FileClassifier.isProtected(""))
        assertFalse(FileClassifier.isProtected("$sd/Download/file.zip"))
        assertFalse(FileClassifier.isProtected("$sd/Android/media/com.whatsapp/WhatsApp/Media/x.mp4"))
        assertFalse(FileClassifier.isProtected("/storage/1234-ABCD/DCIM/a.jpg"))
    }

    @Test fun socialSources() {
        assertEquals("WhatsApp", FileClassifier.socialSource("$sd/Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Video/VID-1.mp4"))
        assertEquals("Telegram", FileClassifier.socialSource("$sd/Telegram/Telegram Video/a.mp4"))
        assertEquals("Downloads", FileClassifier.socialSource("$sd/Download/a.mp4"))
        assertNull(FileClassifier.socialSource("$sd/DCIM/Camera/a.mp4"))
    }
}
