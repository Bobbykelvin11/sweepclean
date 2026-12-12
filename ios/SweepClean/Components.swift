import SwiftUI
import Photos

struct CardBox<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct UsageBar: View {
    var fraction: Double
    var color: Color
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.12))
                Capsule().fill(color).frame(width: max(6, geo.size.width * min(max(fraction, 0), 1)))
            }
        }
        .frame(height: 12)
    }
}

/// Sticky bottom bar: shows exactly how much will be freed and asks before deleting.
struct CleanBar: View {
    var count: Int
    var bytes: Int64
    var total: Int
    var noun: String = "item"
    var bytesKnown: Bool = true
    var onSelectAll: () -> Void
    var onSelectNone: () -> Void
    var onClean: () -> Void
    @State private var confirming = false

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("\(count) of \(total) selected").font(.footnote).foregroundStyle(.secondary)
                Spacer()
                Button("All", action: onSelectAll).font(.footnote.weight(.semibold))
                Button("None", action: onSelectNone).font(.footnote.weight(.semibold)).padding(.leading, 8)
            }
            Button {
                confirming = true
            } label: {
                Text(count == 0 ? "Select \(noun)s to clean" : (bytesKnown ? "Clean \(count) · \(ByteFormat.string(bytes))" : "Delete \(count) \(noun)\(count == 1 ? "" : "s")"))
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 48)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.rose)
            .disabled(count == 0)
        }
        .padding(12)
        .background(.ultraThinMaterial)
        .confirmationDialog(
            "Delete \(count) \(noun)\(count == 1 ? "" : "s")?",
            isPresented: $confirming,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive, action: onClean)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(bytesKnown ? "This frees about \(ByteFormat.string(bytes))." : "This can't be undone.")
        }
    }
}

struct AssetThumbnail: View {
    let asset: PHAsset
    var side: CGFloat = 110
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color.white.opacity(0.06)
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ProgressView().controlSize(.small)
            }
        }
        .frame(width: side, height: side)
        .clipped()
        .task(id: asset.localIdentifier) {
            let opts = PHImageRequestOptions()
            opts.deliveryMode = .opportunistic
            opts.resizeMode = .fast
            opts.isNetworkAccessAllowed = true
            let scale = UIScreen.main.scale
            PHImageManager.default().requestImage(
                for: asset,
                targetSize: CGSize(width: side * scale, height: side * scale),
                contentMode: .aspectFill,
                options: opts
            ) { img, _ in
                if let img { self.image = img }
            }
        }
    }
}

struct SelectableAssetCell: View {
    let item: PhotoItem
    let selected: Bool
    var badge: String? = nil
    var badgeColor: Color = Theme.mint
    var side: CGFloat
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            ZStack(alignment: .topTrailing) {
                AssetThumbnail(asset: item.asset, side: side)
                    .overlay(selected ? Color.black.opacity(0.35) : Color.clear)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? Theme.rose : .white)
                    .shadow(radius: 2)
                    .padding(6)
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 2) {
                    if let badge {
                        Text(badge).font(.caption2.bold()).padding(.horizontal, 5).padding(.vertical, 2)
                            .background(badgeColor, in: Capsule()).foregroundStyle(.black)
                    }
                    Text(item.label).font(.caption2.bold()).foregroundStyle(.white).shadow(radius: 2)
                }
                .padding(5)
            }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct EmptyStateView: View {
    var icon: String
    var title: String
    var message: String
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 44)).foregroundStyle(.secondary)
            Text(title).font(.headline)
            Text(message).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }
}

func formatDuration(_ t: TimeInterval) -> String {
    let s = Int(t.rounded())
    return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
}
