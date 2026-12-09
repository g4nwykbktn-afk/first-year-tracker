import SwiftUI

@main
struct FirstYearApp: App {
    @StateObject private var store = Store()
    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        if let cfg = store.data.config {
            TabView {
                GrowthView(cfg: cfg)
                    .tabItem { Label("Growth", systemImage: "scalemass") }
                MedicineView(cfg: cfg)
                    .tabItem { Label("Medicine", systemImage: "pills") }
                FirstsView(cfg: cfg)
                    .tabItem { Label("Firsts", systemImage: "star") }
                NotesView(cfg: cfg)
                    .tabItem { Label("Notes", systemImage: "square.and.pencil") }
                MoreView(cfg: cfg)
                    .tabItem { Label("More", systemImage: "ellipsis.circle") }
            }
            .tint(.fyBlue)
        } else {
            NavigationStack { SetupView(existing: nil) }
        }
    }
}
