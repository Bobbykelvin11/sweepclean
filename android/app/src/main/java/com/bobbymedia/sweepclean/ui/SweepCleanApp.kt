package com.bobbymedia.sweepclean.ui

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.text.format.DateFormat
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.IntentSenderRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Checkbox
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.bobbymedia.sweepclean.core.ByteFormat
import com.bobbymedia.sweepclean.core.Category
import com.bobbymedia.sweepclean.core.DuplicateGroup
import com.bobbymedia.sweepclean.core.FileEntry
import com.bobbymedia.sweepclean.core.JunkKind
import java.util.Date

enum class Screen(val title: String) {
    HOME("SweepClean"),
    LARGE("Large Files"),
    DUPLICATES("Exact Duplicates"),
    JUNK("Junk & Leftovers"),
    SOCIAL("WhatsApp, Social & Downloads"),
}

private fun Context.launchFirst(intents: List<Intent>) {
    for (intent in intents) {
        try {
            startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            return
        } catch (e: ActivityNotFoundException) {
            continue
        } catch (e: SecurityException) {
            continue
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SweepCleanApp(vm: MainViewModel = viewModel()) {
    val state by vm.state.collectAsStateWithLifecycle()
    val deleteRequest by vm.deleteRequest.collectAsStateWithLifecycle()
    val context = LocalContext.current
    var screen by rememberSaveable { mutableStateOf(Screen.HOME) }

    LifecycleEventEffect(Lifecycle.Event.ON_RESUME) { vm.refreshAccess() }

    val mediaPermissionLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) {
        vm.refreshAccess()
    }
    val deleteLauncher = rememberLauncherForActivityResult(ActivityResultContracts.StartIntentSenderForResult()) { result ->
        vm.onDeleteRequestResult(result.resultCode == android.app.Activity.RESULT_OK)
    }
    LaunchedEffect(deleteRequest) {
        deleteRequest?.let { deleteLauncher.launch(IntentSenderRequest.Builder(it).build()) }
    }

    BackHandler(enabled = screen != Screen.HOME) { screen = Screen.HOME }

    val requestAccess: () -> Unit = {
        val intents = vm.repo.allFilesAccessIntents()
        if (intents.isNotEmpty()) context.launchFirst(intents)
        else mediaPermissionLauncher.launch(vm.repo.mediaPermissions())
    }

    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        topBar = {
            TopAppBar(
                title = { Text(screen.title, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis) },
                navigationIcon = {
                    if (screen != Screen.HOME) {
                        IconButton(onClick = { screen = Screen.HOME }) {
                            Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back")
                        }
                    }
                },
                actions = {
                    IconButton(onClick = { vm.scan() }, enabled = !state.scanning && (state.hasFullAccess || state.hasMediaAccess)) {
                        Icon(Icons.Filled.Refresh, contentDescription = "Rescan")
                    }
                },
                colors = TopAppBarDefaults.topAppBarColors(containerColor = MaterialTheme.colorScheme.background),
            )
        },
    ) { padding ->
        Box(Modifier.padding(padding).fillMaxSize()) {
            when (screen) {
                Screen.HOME -> Dashboard(
                    state = state,
                    onRequestAccess = requestAccess,
                    onMediaFallback = { mediaPermissionLauncher.launch(vm.repo.mediaPermissions()) },
                    onOpen = { screen = it },
                    onScan = { vm.scan() },
                    onAppCache = { context.launchFirst(vm.repo.appStorageIntents()) },
                    onStorageSettings = { context.launchFirst(vm.repo.storageSettingsIntents()) },
                )
                Screen.LARGE -> LargeFilesScreen(state.largeFiles, onClean = vm::clean)
                Screen.DUPLICATES -> DuplicatesScreen(state.duplicates, onClean = vm::clean)
                Screen.JUNK -> JunkScreen(state, onClean = vm::clean)
                Screen.SOCIAL -> SocialScreen(state, onClean = vm::clean)
            }
        }
    }

    if (state.cleaning) {
        AlertDialog(
            onDismissRequest = {},
            confirmButton = {},
            title = { Text("Cleaning…") },
            text = {
                Column {
                    LinearProgressIndicator(
                        progress = { if (state.cleanTotal == 0) 0f else state.cleanDone.toFloat() / state.cleanTotal },
                        modifier = Modifier.fillMaxWidth(),
                    )
                    Spacer(Modifier.height(8.dp))
                    Text("${state.cleanDone} of ${state.cleanTotal}", color = Muted)
                }
            },
        )
    }
    state.summary?.let { s ->
        AlertDialog(
            onDismissRequest = vm::dismissSummary,
            confirmButton = { TextButton(onClick = vm::dismissSummary) { Text("Done") } },
            title = { Text("Freed ${ByteFormat.format(s.freedBytes)}") },
            text = {
                Text(
                    "Removed ${s.deleted} item${if (s.deleted == 1) "" else "s"}." +
                        if (s.failed > 0) " ${s.failed} couldn't be removed (kept safe or no permission)." else "",
                )
            },
        )
    }
}

// ---------------------------------------------------------------- Dashboard

@Composable
private fun Dashboard(
    state: UiState,
    onRequestAccess: () -> Unit,
    onMediaFallback: () -> Unit,
    onOpen: (Screen) -> Unit,
    onScan: () -> Unit,
    onAppCache: () -> Unit,
    onStorageSettings: () -> Unit,
) {
    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 16.dp, vertical = 8.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        StorageCard(state, onStorageSettings)
        if (!state.hasFullAccess) AccessCard(state, onRequestAccess, onMediaFallback)
        if (state.scanning) {
            CardBox {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    CircularProgressIndicator(Modifier.size(22.dp), strokeWidth = 2.5.dp)
                    Spacer(Modifier.width(12.dp))
                    Text(state.scanStatus.ifBlank { "Scanning…" })
                }
            }
        } else if (!state.scanned && (state.hasFullAccess || state.hasMediaAccess)) {
            Button(onClick = onScan, modifier = Modifier.fillMaxWidth().height(52.dp)) { Text("Scan my storage", fontSize = 16.sp) }
        }
        if (state.scanned) {
            BreakdownCard(state)
            Text("Clean up", fontWeight = FontWeight.Bold, fontSize = 18.sp)
            ToolCard("Large Files", "Files over 25 MB", state.largeFiles.size, state.largeFiles.sumOf { it.size }, Amber) { onOpen(Screen.LARGE) }
            ToolCard("Exact Duplicates", "Byte-identical copies (keeps 1 original)", state.duplicates.sumOf { it.extras.size }, state.duplicates.sumOf { it.reclaimable }, Rose) { onOpen(Screen.DUPLICATES) }
            ToolCard("Junk & Leftovers", "Temp, logs, backups, caches, old APKs, empty folders", state.junk.size, state.junk.sumOf { it.entry.size }, Mint) { onOpen(Screen.JUNK) }
            ToolCard("WhatsApp, Social & Downloads", "Forwarded videos, images and downloads", state.social.size, state.social.sumOf { it.entry.size }, Sky) { onOpen(Screen.SOCIAL) }
        }
        CardBox {
            Text("Other apps' caches", fontWeight = FontWeight.SemiBold)
            Spacer(Modifier.height(4.dp))
            Text(
                "Android keeps each app's private cache locked away from other apps. Open App Storage, pick a heavy app, then tap Storage → Clear cache.",
                color = Muted,
                fontSize = 13.sp,
            )
            Spacer(Modifier.height(10.dp))
            OutlinedButton(onClick = onAppCache, modifier = Modifier.fillMaxWidth()) { Text("Open App Storage") }
        }
        Spacer(Modifier.height(24.dp))
    }
}

@Composable
private fun CardBox(content: @Composable () -> Unit) {
    Surface(color = Card, shape = RoundedCornerShape(18.dp), modifier = Modifier.fillMaxWidth()) {
        Column(Modifier.padding(16.dp)) { content() }
    }
}

@Composable
private fun StorageCard(state: UiState, onStorageSettings: () -> Unit) {
    val s = state.stats
    CardBox {
        Row(verticalAlignment = Alignment.Bottom) {
            Text(ByteFormat.format(s.used), fontSize = 30.sp, fontWeight = FontWeight.Bold)
            Spacer(Modifier.width(6.dp))
            Text("of ${ByteFormat.format(s.total)} used", color = Muted, modifier = Modifier.padding(bottom = 5.dp))
        }
        Spacer(Modifier.height(10.dp))
        val fraction = s.usedFraction
        LinearProgressIndicator(
            progress = { fraction },
            modifier = Modifier.fillMaxWidth().height(12.dp).clip(RoundedCornerShape(6.dp)),
            color = if (fraction > 0.9f) Rose else if (fraction > 0.75f) Amber else Sky,
            trackColor = Color(0xFF334155),
        )
        Spacer(Modifier.height(8.dp))
        Row {
            Text("${ByteFormat.format(s.free)} free", color = Mint, fontWeight = FontWeight.SemiBold)
            Spacer(Modifier.weight(1f))
            Text("Storage settings", color = Sky, modifier = Modifier.clickable(onClick = onStorageSettings))
        }
    }
}

@Composable
private fun AccessCard(state: UiState, onRequestAccess: () -> Unit, onMediaFallback: () -> Unit) {
    Surface(color = Color(0xFF1E3A5F), shape = RoundedCornerShape(18.dp), modifier = Modifier.fillMaxWidth()) {
        Column(Modifier.padding(16.dp)) {
            Text("Allow All files access", fontWeight = FontWeight.Bold, fontSize = 17.sp)
            Spacer(Modifier.height(4.dp))
            Text(
                "To find junk, duplicates and big files in every folder (WhatsApp, Downloads, Telegram…), turn on \"Allow access to manage all files\" for SweepClean, then come back.",
                color = Color(0xFFCBD5E1),
                fontSize = 13.sp,
            )
            Spacer(Modifier.height(12.dp))
            Button(onClick = onRequestAccess, modifier = Modifier.fillMaxWidth()) { Text("Grant All files access") }
            if (!state.hasMediaAccess) {
                TextButton(onClick = onMediaFallback, modifier = Modifier.fillMaxWidth()) { Text("Only scan photos, videos & music for now") }
            } else if (state.usedMediaStore) {
                Text("Limited mode: only media files are scanned.", color = Amber, fontSize = 12.sp)
            }
        }
    }
}

@Composable
private fun BreakdownCard(state: UiState) {
    val totals = state.categoryTotals
    val sum = totals.values.sum().coerceAtLeast(1)
    CardBox {
        Text("What's using space", fontWeight = FontWeight.SemiBold)
        Text("${state.fileCount} files scanned" + if (state.usedMediaStore) " (media only)" else "", color = Muted, fontSize = 12.sp)
        Spacer(Modifier.height(10.dp))
        Row(Modifier.fillMaxWidth().height(14.dp).clip(RoundedCornerShape(7.dp))) {
            Category.entries.forEach { c ->
                val v = totals[c] ?: 0L
                if (v > 0) Box(Modifier.weight(v.toFloat() / sum).fillMaxSize().background(categoryColor(c)))
            }
        }
        Spacer(Modifier.height(10.dp))
        Category.entries.forEach { c ->
            Row(Modifier.fillMaxWidth().padding(vertical = 3.dp), verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(10.dp).clip(CircleShape).background(categoryColor(c)))
                Spacer(Modifier.width(8.dp))
                Text(c.label)
                Spacer(Modifier.weight(1f))
                Text(ByteFormat.format(totals[c] ?: 0L), color = Muted)
            }
        }
    }
}

@Composable
private fun ToolCard(title: String, subtitle: String, count: Int, bytes: Long, accent: Color, onClick: () -> Unit) {
    Surface(color = Card, shape = RoundedCornerShape(18.dp), modifier = Modifier.fillMaxWidth().clickable(onClick = onClick)) {
        Row(Modifier.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(12.dp).clip(CircleShape).background(accent))
            Spacer(Modifier.width(12.dp))
            Column(Modifier.weight(1f)) {
                Text(title, fontWeight = FontWeight.SemiBold)
                Text(subtitle, color = Muted, fontSize = 12.sp)
            }
            Column(horizontalAlignment = Alignment.End) {
                Text(ByteFormat.format(bytes), fontWeight = FontWeight.Bold, color = accent)
                Text("$count items", color = Muted, fontSize = 12.sp)
            }
        }
    }
}

// ---------------------------------------------------------------- Review lists

private enum class SortBy(val label: String) { SIZE("Size"), NAME("Name"), DATE("Newest") }

private fun List<FileEntry>.sortedByMode(sort: SortBy): List<FileEntry> = when (sort) {
    SortBy.SIZE -> sortedByDescending { it.size }
    SortBy.NAME -> sortedBy { it.name.lowercase() }
    SortBy.DATE -> sortedByDescending { it.lastModified }
}

@Composable
private fun EmptyState(text: String) {
    Box(Modifier.fillMaxSize().padding(32.dp), contentAlignment = Alignment.Center) {
        Text(text, color = Muted)
    }
}

@Composable
private fun ChipRow(content: @Composable () -> Unit) {
    Row(
        Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(horizontal = 12.dp, vertical = 4.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) { content() }
}

@Composable
private fun FileRow(entry: FileEntry, checked: Boolean, onToggle: () -> Unit, tag: String? = null, tagColor: Color = Muted, enabled: Boolean = true) {
    Row(
        Modifier.fillMaxWidth().clickable(enabled = enabled, onClick = onToggle).padding(horizontal = 8.dp, vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Checkbox(checked = checked, onCheckedChange = { onToggle() }, enabled = enabled)
        Column(Modifier.weight(1f)) {
            Text(entry.name.ifBlank { entry.path }, maxLines = 1, overflow = TextOverflow.Ellipsis, fontWeight = FontWeight.Medium)
            Text(
                entry.parent.removePrefix("/storage/emulated/0").ifBlank { "/" },
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                color = Muted,
                fontSize = 12.sp,
            )
            Row {
                if (tag != null) {
                    Text(tag, color = tagColor, fontSize = 11.sp, fontWeight = FontWeight.SemiBold)
                    Spacer(Modifier.width(8.dp))
                }
                if (entry.lastModified > 0) Text(DateFormat.format("d MMM yyyy", Date(entry.lastModified)).toString(), color = Muted, fontSize = 11.sp)
            }
        }
        Spacer(Modifier.width(8.dp))
        Text(if (entry.isDirectory) "folder" else ByteFormat.format(entry.size), fontWeight = FontWeight.SemiBold)
    }
}

@Composable
private fun CleanBar(selected: List<FileEntry>, allCount: Int, onSelectAll: () -> Unit, onSelectNone: () -> Unit, onClean: (List<FileEntry>) -> Unit) {
    var confirm by remember { mutableStateOf(false) }
    val bytes = selected.sumOf { it.size }
    Surface(color = Card, tonalElevation = 3.dp) {
        Column(Modifier.fillMaxWidth().padding(12.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("${selected.size} of $allCount selected", color = Muted, fontSize = 13.sp)
                Spacer(Modifier.weight(1f))
                TextButton(onClick = onSelectAll) { Text("All") }
                TextButton(onClick = onSelectNone) { Text("None") }
            }
            Button(
                onClick = { confirm = true },
                enabled = selected.isNotEmpty(),
                modifier = Modifier.fillMaxWidth().height(50.dp),
                colors = ButtonDefaults.buttonColors(containerColor = Rose, contentColor = Color.White),
            ) {
                Text(if (selected.isEmpty()) "Select items to clean" else "Clean ${selected.size} · ${ByteFormat.format(bytes)}", fontWeight = FontWeight.Bold)
            }
        }
    }
    if (confirm) {
        AlertDialog(
            onDismissRequest = { confirm = false },
            title = { Text("Delete ${selected.size} item${if (selected.size == 1) "" else "s"}?") },
            text = { Text("This frees ${ByteFormat.format(bytes)}. Deleted files can't be recovered.") },
            confirmButton = {
                TextButton(onClick = { confirm = false; onClean(selected) }) { Text("Delete", color = Rose, fontWeight = FontWeight.Bold) }
            },
            dismissButton = { TextButton(onClick = { confirm = false }) { Text("Cancel") } },
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun LargeFilesScreen(files: List<FileEntry>, onClean: (List<FileEntry>) -> Unit) {
    var sort by rememberSaveable { mutableStateOf(SortBy.SIZE) }
    var filter by rememberSaveable { mutableStateOf<Category?>(null) }
    var selected by remember(files) { mutableStateOf(setOf<String>()) }
    val shown = files.filter { filter == null || it.category == filter }.sortedByMode(sort)
    Column(Modifier.fillMaxSize()) {
        ChipRow {
            SortBy.entries.forEach { s -> FilterChip(selected = sort == s, onClick = { sort = s }, label = { Text(s.label) }) }
        }
        ChipRow {
            FilterChip(selected = filter == null, onClick = { filter = null }, label = { Text("All types") })
            Category.entries.filter { c -> files.any { it.category == c } }.forEach { c ->
                FilterChip(selected = filter == c, onClick = { filter = c }, label = { Text(c.label) })
            }
        }
        if (shown.isEmpty()) {
            Box(Modifier.weight(1f)) { EmptyState("No files over 25 MB here.") }
        } else {
            LazyColumn(Modifier.weight(1f)) {
                items(shown, key = { it.path }) { e ->
                    FileRow(e, e.path in selected, onToggle = { selected = if (e.path in selected) selected - e.path else selected + e.path }, tag = e.category.label, tagColor = categoryColor(e.category))
                }
            }
        }
        CleanBar(
            selected = shown.filter { it.path in selected },
            allCount = shown.size,
            onSelectAll = { selected = selected + shown.map { it.path } },
            onSelectNone = { selected = emptySet() },
            onClean = onClean,
        )
    }
}

@Composable
private fun DuplicatesScreen(groups: List<DuplicateGroup>, onClean: (List<FileEntry>) -> Unit) {
    // Extra copies are pre-selected; the original of each group starts unselected.
    var selected by remember(groups) { mutableStateOf(groups.flatMap { g -> g.extras.map { it.path } }.toSet()) }
    val all = groups.flatMap { it.files }
    Column(Modifier.fillMaxSize()) {
        if (groups.isEmpty()) {
            Box(Modifier.weight(1f)) { EmptyState("No exact duplicates found.") }
        } else {
            LazyColumn(Modifier.weight(1f)) {
                groups.forEach { g ->
                    item(key = "h" + g.hash) {
                        Text(
                            "${g.files.size} copies · ${ByteFormat.format(g.size)} each · save ${ByteFormat.format(g.reclaimable)}",
                            color = Sky,
                            fontSize = 13.sp,
                            fontWeight = FontWeight.SemiBold,
                            modifier = Modifier.padding(start = 16.dp, top = 14.dp, bottom = 2.dp),
                        )
                    }
                    items(g.files, key = { g.hash + it.path }) { e ->
                        val isOriginal = e == g.original
                        FileRow(
                            entry = e,
                            checked = e.path in selected,
                            onToggle = {
                                selected = if (e.path in selected) {
                                    selected - e.path
                                } else {
                                    // Always keep at least one copy of every file.
                                    val others = g.files.filter { it.path != e.path }
                                    if (others.all { it.path in selected }) selected else selected + e.path
                                }
                            },
                            tag = if (isOriginal) "KEEP · original" else "extra copy",
                            tagColor = if (isOriginal) Mint else Amber,
                        )
                    }
                }
            }
        }
        CleanBar(
            selected = all.filter { it.path in selected },
            allCount = all.size,
            onSelectAll = { selected = groups.flatMap { g -> g.extras.map { it.path } }.toSet() },
            onSelectNone = { selected = emptySet() },
            onClean = onClean,
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun JunkScreen(state: UiState, onClean: (List<FileEntry>) -> Unit) {
    val items = state.junk
    var filter by rememberSaveable { mutableStateOf<JunkKind?>(null) }
    var selected by remember(items) { mutableStateOf(items.map { it.entry.path }.toSet()) }
    val shown = items.filter { filter == null || it.kind == filter }
    Column(Modifier.fillMaxSize()) {
        if (state.usedMediaStore) {
            Text(
                "Limited mode: grant All files access to find temp files, logs, caches and empty folders.",
                color = Amber,
                fontSize = 12.sp,
                modifier = Modifier.padding(horizontal = 16.dp, vertical = 4.dp),
            )
        }
        ChipRow {
            FilterChip(selected = filter == null, onClick = { filter = null }, label = { Text("All") })
            JunkKind.entries.filter { k -> items.any { it.kind == k } }.forEach { k ->
                FilterChip(selected = filter == k, onClick = { filter = k }, label = { Text("${k.label} (${items.count { it.kind == k }})") })
            }
        }
        if (shown.isEmpty()) {
            Box(Modifier.weight(1f)) { EmptyState("No junk found. Nice and clean!") }
        } else {
            LazyColumn(Modifier.weight(1f)) {
                items(shown, key = { it.entry.path }) { j ->
                    val e = j.entry
                    FileRow(e, e.path in selected, onToggle = { selected = if (e.path in selected) selected - e.path else selected + e.path }, tag = j.kind.label, tagColor = Mint)
                }
            }
        }
        CleanBar(
            selected = shown.map { it.entry }.filter { it.path in selected },
            allCount = shown.size,
            onSelectAll = { selected = selected + shown.map { it.entry.path } },
            onSelectNone = { selected = emptySet() },
            onClean = onClean,
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun SocialScreen(state: UiState, onClean: (List<FileEntry>) -> Unit) {
    val items = state.social
    var source by rememberSaveable { mutableStateOf<String?>(null) }
    var type by rememberSaveable { mutableStateOf<Category?>(null) }
    var selected by remember(items) { mutableStateOf(setOf<String>()) }
    val sources = items.map { it.source }.distinct()
    val shown = items.filter { (source == null || it.source == source) && (type == null || it.entry.category == type) }
    Column(Modifier.fillMaxSize()) {
        ChipRow {
            FilterChip(selected = source == null, onClick = { source = null }, label = { Text("All sources") })
            sources.forEach { s -> FilterChip(selected = source == s, onClick = { source = s }, label = { Text(s) }) }
        }
        ChipRow {
            FilterChip(selected = type == null, onClick = { type = null }, label = { Text("All types") })
            listOf(Category.VIDEOS, Category.PHOTOS, Category.AUDIO, Category.DOCUMENTS, Category.APKS).forEach { c ->
                FilterChip(selected = type == c, onClick = { type = c }, label = { Text(c.label) })
            }
        }
        if (shown.isEmpty()) {
            Box(Modifier.weight(1f)) { EmptyState("Nothing here.") }
        } else {
            LazyColumn(Modifier.weight(1f)) {
                items(shown, key = { it.entry.path }) { s ->
                    val e = s.entry
                    FileRow(e, e.path in selected, onToggle = { selected = if (e.path in selected) selected - e.path else selected + e.path }, tag = s.source + " · " + e.category.label, tagColor = categoryColor(e.category))
                }
            }
        }
        CleanBar(
            selected = shown.map { it.entry }.filter { it.path in selected },
            allCount = shown.size,
            onSelectAll = { selected = selected + shown.map { it.entry.path } },
            onSelectNone = { selected = emptySet() },
            onClean = onClean,
        )
    }
}
