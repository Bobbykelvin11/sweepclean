import SwiftUI

struct FilesCleanerView: View {
    @EnvironmentObject var model: FolderScanner
    @State private var picking = false
    @State private var mode = 0
    @State private var selected = Set<String>()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if model.folderURL == nil {
                    Spacer()
                    EmptyStateView(icon: "folder.badge.questionmark", title: "Pick a folder",
                                   message: "Choose any folder in Files (On My iPhone, iCloud Drive, Downloads, a USB drive…) to find big files and exact duplicates.")
                    Button("Choose Folder") { picking = true }.buttonStyle(.borderedProminent)
                    Spacer()
                } else {
                    header
                    Picker("Mode", selection: $mode) {
                        Text("Large files").tag(0)
                        Text("Duplicates").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 12)
                    if model.scanning {
                        Spacer()
                        ProgressView(model.status)
                        Spacer()
                    } else if mode == 0 {
                        largeList
                    } else {
                        duplicateList
                    }
                    CleanBar(
                        count: chosen.count, bytes: chosen.reduce(0) { $0 + $1.size }, total: visible.count, noun: "file",
                        onSelectAll: { selected = mode == 0 ? Set(model.large.map(\.id)) : Set(model.groups.flatMap(\.extras).map(\.id)) },
                        onSelectNone: { selected = [] },
                        onClean: { model.delete(chosen); selected = [] }
                    )
                }
            }
            .navigationTitle("Files")
            .toolbar {
                if model.folderURL != nil {
                    Button("Change") { picking = true }
                }
            }
            .sheet(isPresented: $picking) {
                FolderPicker { url in
                    picking = false
                    selected = []
                    model.open(url)
                }
                .ignoresSafeArea()
            }
            .alert("Files", isPresented: Binding(get: { model.message != nil }, set: { if !$0 { model.message = nil } })) {
                Button("OK") { model.message = nil }
            } message: { Text(model.message ?? "") }
            .onChange(of: model.groups.count) { _ in
                if mode == 1 || selected.isEmpty { selected.formUnion(model.groups.flatMap(\.extras).map(\.id)) }
            }
            .onChange(of: mode) { _ in
                selected = mode == 1 ? Set(model.groups.flatMap(\.extras).map(\.id)) : []
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(model.folderURL?.lastPathComponent ?? "", systemImage: "folder.fill").font(.headline)
            Text("\(model.files.count) files · \(ByteFormat.string(model.totalBytes)) · duplicates waste \(ByteFormat.string(model.reclaimable))")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
    }

    private var visible: [ScannedFile] { mode == 0 ? model.large : model.groups.flatMap(\.files) }
    private var chosen: [ScannedFile] { visible.filter { selected.contains($0.id) } }

    private var largeList: some View {
        List {
            Section {
                HStack {
                    Text("Bigger than \(Int(model.largeThresholdMB)) MB").font(.footnote)
                    Slider(value: $model.largeThresholdMB, in: 5...500, step: 5)
                }
            }
            if model.large.isEmpty {
                Text("No files that big here.").foregroundStyle(.secondary)
            }
            ForEach(model.large) { f in fileRow(f, tag: nil) }
        }
        .listStyle(.insetGrouped)
    }

    private var duplicateList: some View {
        List {
            if model.groups.isEmpty {
                Text("No exact duplicates in this folder.").foregroundStyle(.secondary)
            }
            ForEach(model.groups) { g in
                Section("\(g.files.count) identical copies · \(ByteFormat.string(g.size)) each") {
                    ForEach(g.files) { f in
                        fileRow(f, tag: f.id == g.files.first?.id ? "KEEP" : "copy", group: g)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private func fileRow(_ f: ScannedFile, tag: String?, group: FileDuplicateGroup? = nil) -> some View {
        Button {
            if selected.contains(f.id) {
                selected.remove(f.id)
            } else {
                if let g = group, g.files.filter({ $0.id != f.id }).allSatisfy({ selected.contains($0.id) }) { return }
                selected.insert(f.id)
            }
        } label: {
            HStack {
                Image(systemName: selected.contains(f.id) ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected.contains(f.id) ? Theme.rose : .secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(f.name).lineLimit(1)
                    Text(relativePath(f)).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                VStack(alignment: .trailing) {
                    Text(ByteFormat.string(f.size)).font(.subheadline.weight(.semibold))
                    if let tag { Text(tag).font(.caption2.bold()).foregroundStyle(tag == "KEEP" ? Theme.mint : Theme.amber) }
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func relativePath(_ f: ScannedFile) -> String {
        guard let root = model.folderURL?.path else { return f.url.deletingLastPathComponent().path }
        let p = f.url.deletingLastPathComponent().path
        return p.hasPrefix(root) ? (root as NSString).lastPathComponent + String(p.dropFirst(root.count)) : p
    }
}
