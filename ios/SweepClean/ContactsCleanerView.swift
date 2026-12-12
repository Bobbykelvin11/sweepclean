import SwiftUI
import Contacts

struct ContactsCleanerView: View {
    @EnvironmentObject var model: ContactsCleaner
    @State private var selected = Set<String>()
    @State private var preselectedFor = -1

    var body: some View {
        NavigationStack {
            Group {
                if !model.hasAccess {
                    VStack(spacing: 16) {
                        EmptyStateView(icon: "person.crop.circle.badge.questionmark", title: "Contacts access needed",
                                       message: "SweepClean finds duplicate names, numbers and emails, plus empty contacts. Everything stays on your iPhone.")
                        if model.status == .denied || model.status == .restricted {
                            Button("Open Settings") {
                                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                            }.buttonStyle(.borderedProminent)
                        } else {
                            Button("Allow Contacts Access") { Task { await model.requestAccessAndScan() } }.buttonStyle(.borderedProminent)
                        }
                    }
                } else if model.scanning && !model.scanned {
                    ProgressView("Reading contacts…")
                } else if !model.scanned {
                    VStack(spacing: 16) {
                        EmptyStateView(icon: "person.2", title: "Ready", message: "Scan your contacts for duplicates and empty cards.")
                        Button("Scan Contacts") { Task { await model.scan() } }.buttonStyle(.borderedProminent)
                    }
                } else {
                    content
                }
            }
            .navigationTitle("Contacts")
            .toolbar {
                if model.hasAccess {
                    Button { Task { await model.scan() } } label: { Image(systemName: "arrow.clockwise") }.disabled(model.scanning)
                }
            }
            .alert("Contacts", isPresented: Binding(get: { model.message != nil }, set: { if !$0 { model.message = nil } })) {
                Button("OK") { model.message = nil }
            } message: { Text(model.message ?? "") }
        }
    }

    private var allRows: [ContactRecord] { model.groups.flatMap(\.contacts) + model.empty + model.nameless }

    private var content: some View {
        VStack(spacing: 0) {
            List {
                Section {
                    Text("\(model.total) contacts · \(model.groups.count) duplicate groups · \(model.empty.count) empty · \(model.nameless.count) without a name")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if model.groups.isEmpty && model.empty.isEmpty && model.nameless.isEmpty {
                    Section { Text("Your contacts look clean.").foregroundStyle(.secondary) }
                }
                ForEach(model.groups) { g in
                    Section(g.reasons.map(\.rawValue).joined(separator: " · ")) {
                        ForEach(g.contacts) { c in
                            contactRow(c, keep: c.id == g.contacts.first?.id)
                        }
                    }
                }
                if !model.empty.isEmpty {
                    Section("Empty contacts (no name, number or email)") {
                        ForEach(model.empty) { c in contactRow(c, keep: false) }
                    }
                }
                if !model.nameless.isEmpty {
                    Section("No name (has a number or email) — review") {
                        ForEach(model.nameless) { c in contactRow(c, keep: false) }
                    }
                }
            }
            .listStyle(.insetGrouped)
            CleanBar(
                count: selected.count, bytes: 0, total: allRows.count, noun: "contact", bytesKnown: false,
                onSelectAll: { selected = defaultSelection },
                onSelectNone: { selected = [] },
                onClean: { let ids = selected; Task { await model.delete(ids: ids); selected = [] } }
            )
        }
        .onAppear(perform: preselect)
        .onChange(of: model.total) { _ in preselect() }
    }

    private var defaultSelection: Set<String> {
        Set(model.groups.flatMap(\.extras).map(\.id) + model.empty.map(\.id))
    }

    private func preselect() {
        if preselectedFor != model.total { selected = defaultSelection; preselectedFor = model.total }
    }

    private func contactRow(_ c: ContactRecord, keep: Bool) -> some View {
        Button {
            if selected.contains(c.id) { selected.remove(c.id) } else { selected.insert(c.id) }
        } label: {
            HStack {
                Image(systemName: selected.contains(c.id) ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected.contains(c.id) ? Theme.rose : .secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(c.displayName).font(.body.weight(.medium))
                    let detail = (c.phones + c.emails).joined(separator: " · ")
                    if !detail.isEmpty { Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                }
                Spacer()
                if keep { Text("KEEP").font(.caption2.bold()).foregroundStyle(Theme.mint) }
            }
        }
        .buttonStyle(.plain)
    }
}
