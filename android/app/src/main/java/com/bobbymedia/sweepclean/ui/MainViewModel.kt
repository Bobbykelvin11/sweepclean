package com.bobbymedia.sweepclean.ui

import android.app.Application
import android.app.PendingIntent
import android.content.IntentSender
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.bobbymedia.sweepclean.core.Category
import com.bobbymedia.sweepclean.core.DuplicateFinder
import com.bobbymedia.sweepclean.core.DuplicateGroup
import com.bobbymedia.sweepclean.core.FileClassifier
import com.bobbymedia.sweepclean.core.FileEntry
import com.bobbymedia.sweepclean.core.FileWalker
import com.bobbymedia.sweepclean.core.JunkItem
import com.bobbymedia.sweepclean.core.ScanAnalyzer
import com.bobbymedia.sweepclean.core.SocialItem
import com.bobbymedia.sweepclean.data.Cleaner
import com.bobbymedia.sweepclean.data.StorageRepository
import com.bobbymedia.sweepclean.data.StorageStats
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

data class UiState(
    val stats: StorageStats = StorageStats(0, 0),
    val hasFullAccess: Boolean = false,
    val hasMediaAccess: Boolean = false,
    val scanning: Boolean = false,
    val scanStatus: String = "",
    val scanned: Boolean = false,
    val usedMediaStore: Boolean = false,
    val fileCount: Int = 0,
    val categoryTotals: Map<Category, Long> = emptyMap(),
    val largeFiles: List<FileEntry> = emptyList(),
    val duplicates: List<DuplicateGroup> = emptyList(),
    val junk: List<JunkItem> = emptyList(),
    val social: List<SocialItem> = emptyList(),
    val cleaning: Boolean = false,
    val cleanDone: Int = 0,
    val cleanTotal: Int = 0,
    val summary: CleanSummary? = null,
)

data class CleanSummary(val freedBytes: Long, val deleted: Int, val failed: Int)

class MainViewModel(app: Application) : AndroidViewModel(app) {
    val repo = StorageRepository(app)
    private val _state = MutableStateFlow(UiState())
    val state: StateFlow<UiState> = _state.asStateFlow()

    private val _deleteRequest = MutableStateFlow<IntentSender?>(null)
    val deleteRequest: StateFlow<IntentSender?> = _deleteRequest.asStateFlow()
    private var pendingMediaStore: List<FileEntry> = emptyList()
    private var pendingOutcome: Cleaner.Outcome? = null
    private var scanJob: Job? = null

    init {
        refreshAccess()
    }

    fun refreshAccess() {
        val full = repo.hasFullAccess()
        val media = repo.hasMediaAccess()
        val before = _state.value
        _state.update { it.copy(stats = repo.stats(), hasFullAccess = full, hasMediaAccess = media) }
        // Re-scan automatically when access was just granted (or on first launch with access).
        if (!before.scanning && (full || media) && (!before.scanned || (full && before.usedMediaStore))) scan()
    }

    fun scan() {
        if (_state.value.scanning) return
        scanJob = viewModelScope.launch {
            _state.update { it.copy(scanning = true, scanStatus = "Looking through your storage…", summary = null) }
            val full = repo.hasFullAccess()
            val result = withContext(Dispatchers.IO) {
                val files: List<FileEntry>
                val empty: List<FileEntry>
                if (full) {
                    val walked = FileWalker(repo.root).walk(
                        onProgress = { n -> _state.update { it.copy(scanStatus = "Found $n files…") } },
                        isCancelled = { !isActive },
                    )
                    files = walked.files
                    empty = walked.emptyFolders
                } else {
                    files = repo.queryMediaStore { n -> _state.update { it.copy(scanStatus = "Found $n media files…") } }
                    empty = emptyList()
                }
                _state.update { it.copy(scanStatus = "Checking for exact duplicates…") }
                val dups = DuplicateFinder.find(files, minSize = 4 * 1024) { done, total ->
                    if (done == total || done % 50 == 0) _state.update { it.copy(scanStatus = "Comparing files $done / $total…") }
                }
                ScanBundle(files, empty, dups)
            }
            _state.update {
                it.copy(
                    scanning = false,
                    scanned = true,
                    scanStatus = "",
                    usedMediaStore = !full,
                    fileCount = result.files.size,
                    stats = repo.stats(),
                    categoryTotals = ScanAnalyzer.categoryTotals(result.files),
                    largeFiles = ScanAnalyzer.largeFiles(result.files),
                    duplicates = result.duplicates,
                    junk = ScanAnalyzer.junk(result.files, result.empty),
                    social = ScanAnalyzer.social(result.files),
                )
            }
        }
    }

    private data class ScanBundle(val files: List<FileEntry>, val empty: List<FileEntry>, val duplicates: List<DuplicateGroup>)

    fun clean(items: List<FileEntry>) {
        if (items.isEmpty() || _state.value.cleaning) return
        viewModelScope.launch {
            _state.update { it.copy(cleaning = true, cleanDone = 0, cleanTotal = items.size, summary = null) }
            val outcome = withContext(Dispatchers.IO) {
                Cleaner.delete(items) { done, total -> _state.update { it.copy(cleanDone = done, cleanTotal = total) } }
            }
            if (outcome.needsMediaStore.isNotEmpty() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                pendingMediaStore = outcome.needsMediaStore
                pendingOutcome = outcome
                try {
                    val uris = outcome.needsMediaStore.mapNotNull { it.uri?.let(Uri::parse) }
                    val pi: PendingIntent = MediaStore.createDeleteRequest(getApplication<Application>().contentResolver, uris)
                    _deleteRequest.value = pi.intentSender
                    return@launch
                } catch (e: Exception) {
                    pendingMediaStore = emptyList()
                    pendingOutcome = null
                }
            }
            finish(outcome.deleted, outcome.failed.size + outcome.needsMediaStore.size)
        }
    }

    /** Result of Android's own "Allow SweepClean to delete these items?" dialog. */
    fun onDeleteRequestResult(approved: Boolean) {
        _deleteRequest.value = null
        val outcome = pendingOutcome ?: return
        val viaStore = pendingMediaStore
        pendingOutcome = null
        pendingMediaStore = emptyList()
        if (approved) finish(outcome.deleted + viaStore, outcome.failed.size)
        else finish(outcome.deleted, outcome.failed.size + viaStore.size)
    }

    private fun finish(deleted: List<FileEntry>, failed: Int) {
        val removed = deleted.map { it.path }.toSet()
        _state.update { s ->
            val totals = s.categoryTotals.toMutableMap()
            deleted.filter { !it.isDirectory }.forEach { e ->
                val c = FileClassifier.category(e.path)
                totals[c] = ((totals[c] ?: 0L) - e.size).coerceAtLeast(0)
            }
            s.copy(
                cleaning = false,
                stats = repo.stats(),
                categoryTotals = totals,
                fileCount = (s.fileCount - deleted.count { !it.isDirectory }).coerceAtLeast(0),
                largeFiles = s.largeFiles.filter { it.path !in removed },
                duplicates = DuplicateFinder.prune(s.duplicates, removed),
                junk = s.junk.filter { it.entry.path !in removed },
                social = s.social.filter { it.entry.path !in removed },
                summary = CleanSummary(deleted.sumOf { it.size }, deleted.size, failed),
            )
        }
    }

    fun dismissSummary() = _state.update { it.copy(summary = null) }
}
