import SwiftUI

struct DashboardView: View {
    @Binding var tab: AppTab
    @EnvironmentObject var photos: PhotoCleaner
    @EnvironmentObject var contacts: ContactsCleaner
    @EnvironmentObject var folder: FolderScanner
    @State private var storage = DeviceStorage.current()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    storageCard
                    reclaimCard
                    toolsGrid
                    tipsCard
                }
                .padding(16)
            }
            .navigationTitle("SweepClean")
            .refreshable { storage = DeviceStorage.current() }
        }
        .onAppear { storage = DeviceStorage.current() }
        .onChange(of: scenePhase) { phase in if phase == .active { storage = DeviceStorage.current() } }
        .onChange(of: photos.lastFreed) { _ in storage = DeviceStorage.current() }
    }

    private var barColor: Color {
        storage.usedFraction > 0.9 ? Theme.rose : (storage.usedFraction > 0.75 ? Theme.amber : Theme.accent)
    }

    private var storageCard: some View {
        CardBox {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(ByteFormat.string(storage.used)).font(.system(size: 32, weight: .bold, design: .rounded))
                Text("of \(ByteFormat.string(storage.total)) used").foregroundStyle(.secondary)
            }
            UsageBar(fraction: storage.usedFraction, color: barColor)
            HStack {
                Text("\(ByteFormat.string(storage.available)) available").foregroundStyle(Theme.mint).font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(Int(storage.usedFraction * 100))% full").font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    private var reclaimCard: some View {
        CardBox {
            Text("Space you can free").font(.headline)
            if !photos.scanned && !folder.scanning && folder.files.isEmpty && !contacts.scanned {
                Text("Run a scan to see what's taking space.").font(.subheadline).foregroundStyle(.secondary)
            }
            row("Duplicate & similar photos", photos.scanned ? ByteFormat.string(photos.bytes(for: .similar)) : "—", Theme.accent)
            row("Huge videos (20 MB+)", photos.scanned ? ByteFormat.string(photos.bytes(for: .videos)) : "—", Theme.rose)
            row("Screenshots & recordings", photos.scanned ? ByteFormat.string(photos.bytes(for: .screenshots)) : "—", Theme.amber)
            row("Blurry photos", photos.scanned ? ByteFormat.string(photos.bytes(for: .blurry)) : "—", .purple)
            row("Duplicate files in Files", folder.folderURL == nil ? "—" : ByteFormat.string(folder.reclaimable), Theme.mint)
            row("Contacts to tidy", contacts.scanned ? "\(contacts.cleanableCount)" : "—", .teal)
            if photos.scanned {
                Divider()
                HStack {
                    Text("Photos & videos total").font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(ByteFormat.string(photos.reclaimable)).font(.headline).foregroundStyle(Theme.accent)
                }
            }
            Button {
                tab = .photos
                Task { await photos.requestAccessAndScan() }
            } label: {
                Label(photos.scanning ? "Scanning photos…" : (photos.scanned ? "Rescan photos" : "Scan photos & videos"), systemImage: "sparkles")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .disabled(photos.scanning)
        }
    }

    private func row(_ title: String, _ value: String, _ color: Color) -> some View {
        HStack {
            Circle().fill(color).frame(width: 9, height: 9)
            Text(title).font(.subheadline)
            Spacer()
            Text(value).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
        }
    }

    private var toolsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            tool("Photos & Videos", "photo.stack", Theme.accent) { tab = .photos }
            tool("Contacts", "person.crop.circle.badge.xmark", .teal) { tab = .contacts }
            tool("Files Folder", "folder.badge.gearshape", Theme.mint) { tab = .files }
            tool("iPhone Storage", "gearshape", Theme.amber) {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
        }
    }

    private func tool(_ title: String, _ icon: String, _ color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: icon).font(.title2).foregroundStyle(color)
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var tipsCard: some View {
        CardBox {
            Label("Honest note about app caches", systemImage: "lock.shield").font(.headline)
            Text("iOS locks every app's private files and caches inside its own sandbox, so no App Store or sideloaded app can clear other apps' caches. SweepClean cleans what iOS lets it reach: your photos, videos, contacts and folders you pick in Files.")
                .font(.footnote).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 6) {
                tip("Safari: Settings › Apps › Safari › Clear History and Website Data")
                tip("Big apps: Settings › General › iPhone Storage › pick an app › Offload App (keeps your data) or Delete App")
                tip("Messages: Settings › Apps › Messages › Keep Messages › 1 Year, and review Large Attachments in iPhone Storage")
                tip("Deleted photos stay in Photos › Recently Deleted for 30 days. Empty it to free the space right away.")
            }
        }
    }

    private func tip(_ s: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "checkmark.circle").foregroundStyle(Theme.mint).font(.footnote)
            Text(s).font(.footnote)
        }
    }
}
