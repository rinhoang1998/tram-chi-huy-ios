import SwiftUI

@main
struct TramChiHuyApp: App {
    @StateObject private var store = HubStore()
    @Environment(\.scenePhase) private var scenePhase

    private var preferredScheme: ColorScheme? {
        if store.themeMode == "dark" { return .dark }
        if store.themeMode == "light" { return .light }
        return nil
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .preferredColorScheme(preferredScheme)
                .onAppear {
                    store.startDiscovery()
                    store.startPolling()
                }
                .onChange(of: scenePhase) { phase in
                    if phase == .active {
                        store.startPolling()
                        if store.isUnlocked {
                            Task {
                                await store.fetchOverview(force: false)
                                if store.activeTab == .agents {
                                    await store.refreshVisibleThreads()
                                }
                            }
                        }
                    } else if phase == .background {
                        store.stopPolling()
                    }
                }
        }
    }
}
