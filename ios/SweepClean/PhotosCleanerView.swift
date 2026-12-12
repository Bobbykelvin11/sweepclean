import SwiftUI
import Photos

struct PhotosCleanerView: View {
    @EnvironmentObject var model: PhotoCleaner
    @State private var section: PhotoCleaner.Section = .similar

    var body: some View {
        NavigationStack {
            Group {
                if !model.hasAccess {
                    accessView
                } else if model.scanning {
                    scanningView
                } else if !model.scanned {
                    startView
                } else {
                    VStack(spacing: 0) {
                        Picker("Section", selection: $section) {
                            ForEach(PhotoCleaner.Section.allCases) { s in Text(s.rawValue).tag(s) }
                        }
                        .pickerStyle(.segmented)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        switch section {
                        case .similar: SimilarSectionView()
                        case .videos: AssetListSection(items: model.hugeVideos, title: "Videos 20 MB+, largest first", emptyText: "No huge videos.", preselectAll: false)
                        case .screenshots: AssetListSection(items: model.screenshots, title: "Screenshots & screen recordings", emptyText: "No screenshots or recordings.", preselectAll: false)
                        case .blurry: BlurrySectionView()
                        }
                    }
                }
            }
            .navigationTitle(model.scanned ? section.title : "Photos & Videos")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if model.hasAccess && !model.scanning {
                    Button { model.scan() } label: { Image(systemName: "arrow.clockwise") }
                }
            }
            .alert("Done", isPresented: Binding(get: { model.lastFreed != nil }, set: { if !$0 { model.lastFreed = nil } })) {
                Button("OK") { model.lastFreed = nil }
            } message: {
                Text("Moved \(ByteFormat.string(model.lastFreed ?? 0)) to Recently Deleted. Empty it in Photos to free the space now.")
            }
            .alert("Not deleted", isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })) {
                Button("OK") { model.errorMessage = nil }
            } message: {
                Text(model.errorMessage ?? "")
            }
        }
    }

    private var accessView: some View {
        VStack(spacing: 16) {
            EmptyStateView(icon: "photo.badge.exclamationmark", title: "Photo access needed",
                           message: "SweepClean looks for duplicate, similar, blurry and oversized photos and videos right on your iPhone. Nothing is uploaded.")
            if model.authorization == .denied || model.authorization == .restricted {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }.buttonStyle(.borderedProminent)
            } else {
                Button("Allow Photo Access") { Task { await model.requestAccessAndScan() } }.buttonStyle(.borderedProminent)
            }
        }
    }

    private var startView: some View {
        VStack(spacing: 16) {
            EmptyStateView(icon: "sparkles", title: "Ready to scan", message: "Finds huge videos, duplicate & similar shots, screenshots, screen recordings and blurry photos.")
            if model.authorization == .limited {
                Text("Limited access: only the photos you shared with SweepClean are scanned.").font(.footnote).foregroundStyle(Theme.amber)
            }
            Button("Scan Library") { model.scan() }.buttonStyle(.borderedProminent)
        }
    }

    private var scanningView: some View {
        VStack(spacing: 16) {
            ProgressView(value: model.progress).padding(.horizontal, 40)
            Text(model.status).font(.subheadline).foregroundStyle(.secondary)
            Text("Keep SweepClean open. Large libraries take a few minutes.").font(.footnote).foregroundStyle(.secondary)
            Button("Stop", role: .cancel) { model.cancel() }
        }
        .frame(maxHeight: .infinity)
    }
}

private let gridColumns = [GridItem(.adaptive(minimum: 104), spacing: 6)]

struct AssetListSection: View {
    @EnvironmentObject var model: PhotoCleaner
    let items: [PhotoItem]
    let title: String
    let emptyText: String
    let preselectAll: Bool
    @State private var selected = Set<String>()

    var body: some View {
        VStack(spacing: 0) {
            if items.isEmpty {
                EmptyStateView(icon: "checkmark.seal", title: "All clear", message: emptyText).frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    HStack {
                        Text("\(title) · \(items.count) · \(ByteFormat.string(items.reduce(0) { $0 + $1.size }))")
                            .font(.footnote).foregroundStyle(.secondary)
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    LazyVGrid(columns: gridColumns, spacing: 6) {
                        ForEach(items) { item in
                            SelectableAssetCell(item: item, selected: selected.contains(item.id),
                                                badge: item.isScreenRecording ? "REC" : nil, badgeColor: Theme.rose, side: 110) {
                                toggle(item.id)
                            }
                        }
                    }
                    .padding(.horizontal, 6)
                }
            }
            CleanBar(
                count: chosen.count, bytes: chosen.reduce(0) { $0 + $1.size }, total: items.count,
                onSelectAll: { selected = Set(items.map(\.id)) },
                onSelectNone: { selected = [] },
                onClean: { let c = chosen; Task { await model.delete(c); selected.subtract(c.map(\.id)) } }
            )
        }
        .onAppear { if preselectAll && selected.isEmpty { selected = Set(items.map(\.id)) } }
    }

    private var chosen: [PhotoItem] { items.filter { selected.contains($0.id) } }
    private func toggle(_ id: String) { if selected.contains(id) { selected.remove(id) } else { selected.insert(id) } }
}

struct SimilarSectionView: View {
    @EnvironmentObject var model: PhotoCleaner
    @State private var selected = Set<String>()
    @State private var initialized = false

    var body: some View {
        VStack(spacing: 0) {
            if model.clusters.isEmpty {
                EmptyStateView(icon: "checkmark.seal", title: "No look-alikes", message: "No duplicate or similar photos found.").frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        ForEach(model.clusters) { cluster in
                            VStack(alignment: .leading, spacing: 6) {
                                Text("\(cluster.isExact ? "Duplicates" : "Similar") · \(cluster.items.count) photos · save \(ByteFormat.string(cluster.extras.reduce(0) { $0 + $1.size }))")
                                    .font(.footnote.weight(.semibold)).foregroundStyle(Theme.accent)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 6) {
                                        ForEach(cluster.items) { item in
                                            SelectableAssetCell(item: item, selected: selected.contains(item.id),
                                                                badge: item.id == cluster.keeper.id ? "BEST · KEEP" : nil, side: 120) {
                                                toggle(item, in: cluster)
                                            }
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 12)
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
            let all = model.clusters.flatMap(\.items)
            CleanBar(
                count: chosen.count, bytes: chosen.reduce(0) { $0 + $1.size }, total: all.count,
                onSelectAll: { selected = Set(model.clusters.flatMap(\.extras).map(\.id)) },
                onSelectNone: { selected = [] },
                onClean: { let c = chosen; Task { await model.delete(c); selected.subtract(c.map(\.id)) } }
            )
        }
        .onAppear {
            if !initialized { selected = Set(model.clusters.flatMap(\.extras).map(\.id)); initialized = true }
        }
    }

    private var chosen: [PhotoItem] { model.clusters.flatMap(\.items).filter { selected.contains($0.id) } }

    /// Never lets every photo in a group be selected: one copy always stays.
    private func toggle(_ item: PhotoItem, in cluster: PhotoCluster) {
        if selected.contains(item.id) {
            selected.remove(item.id)
        } else {
            let others = cluster.items.filter { $0.id != item.id }
            if others.allSatisfy({ selected.contains($0.id) }) { return }
            selected.insert(item.id)
        }
    }
}

struct BlurrySectionView: View {
    @EnvironmentObject var model: PhotoCleaner
    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("Strictness").font(.footnote)
                    Slider(value: $model.blurThreshold, in: 15...150)
                }
                Text("Higher finds more (softer) photos. Lower shows only the blurriest.").font(.caption2).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            AssetListSection(items: model.blurry, title: "Blurriest first", emptyText: "No blurry photos at this strictness.", preselectAll: false)
        }
    }
}
