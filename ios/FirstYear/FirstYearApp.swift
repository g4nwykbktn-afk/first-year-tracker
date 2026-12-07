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
    @State private var addingNote = false

    var body: some View {
        if let cfg = store.data.config {
            ZStack(alignment: .bottomTrailing) {
                TabView {
                    WeekView(cfg: cfg)
                        .tabItem { Label("This week", systemImage: "calendar") }
                    GrowthView(cfg: cfg)
                        .tabItem { Label("Growth", systemImage: "chart.line.uptrend.xyaxis") }
                    LogView(cfg: cfg)
                        .tabItem { Label("Log", systemImage: "list.bullet.rectangle") }
                    FlagsView(cfg: cfg)
                        .tabItem { Label("Red flags", systemImage: "exclamationmark.triangle") }
                    ExportView(cfg: cfg)
                        .tabItem { Label("Export", systemImage: "square.and.arrow.up") }
                }
                .tint(.fyBlue)
                Button {
                    addingNote = true
                } label: {
                    Label("Note", systemImage: "plus")
                        .font(.headline)
                        .padding(.horizontal, 20)
                        .frame(height: 52)
                        .background(Color.fyCoral)
                        .foregroundColor(.white)
                        .clipShape(Capsule())
                        .shadow(radius: 6, y: 3)
                }
                .padding(.trailing, 18)
                .padding(.bottom, 64)
                .accessibilityLabel("Add a quick note")
            }
            .sheet(isPresented: $addingNote) { NoteEditor(cfg: cfg, existing: nil).environmentObject(store) }
        } else {
            NavigationStack { SetupView(existing: nil) }
        }
    }
}
