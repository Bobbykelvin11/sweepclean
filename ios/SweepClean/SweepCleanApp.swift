import SwiftUI

@main
struct SweepCleanApp: App {
    @StateObject private var photos = PhotoCleaner()
    @StateObject private var contacts = ContactsCleaner()
    @StateObject private var folder = FolderScanner()
    @State private var tab: AppTab = .home

    var body: some Scene {
        WindowGroup {
            TabView(selection: $tab) {
                DashboardView(tab: $tab)
                    .tabItem { Label("Home", systemImage: "gauge.with.dots.needle.50percent") }
                    .tag(AppTab.home)
                PhotosCleanerView()
                    .tabItem { Label("Photos", systemImage: "photo.on.rectangle.angled") }
                    .tag(AppTab.photos)
                ContactsCleanerView()
                    .tabItem { Label("Contacts", systemImage: "person.2.crop.square.stack") }
                    .tag(AppTab.contacts)
                FilesCleanerView()
                    .tabItem { Label("Files", systemImage: "folder") }
                    .tag(AppTab.files)
            }
            .tint(Theme.accent)
            .environmentObject(photos)
            .environmentObject(contacts)
            .environmentObject(folder)
            .preferredColorScheme(.dark)
        }
    }
}

enum AppTab: Hashable { case home, photos, contacts, files }

enum Theme {
    static let accent = Color(red: 0.22, green: 0.74, blue: 0.97)
    static let mint = Color(red: 0.20, green: 0.83, blue: 0.60)
    static let amber = Color(red: 0.98, green: 0.75, blue: 0.14)
    static let rose = Color(red: 0.98, green: 0.44, blue: 0.52)
    static let card = Color(white: 0.12)
}
