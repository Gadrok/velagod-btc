import SwiftUI

@main
struct DXYBitcoinApp: App {
    @State private var store = MarketStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .task {
                    SignalNotifier.requestPermission()
                    await store.load()
                }
                .task {
                    // Mientras la app está abierta: comprobación cada 15 minutos.
                    while !Task.isCancelled {
                        try? await Task.sleep(for: .seconds(15 * 60))
                        await store.load()
                    }
                }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                Task { await store.refreshIfStale() }
            case .background:
                BackgroundRefresh.schedule()
            default:
                break
            }
        }
        .backgroundTask(.appRefresh(BackgroundRefresh.taskID)) {
            BackgroundRefresh.schedule()
            await BackgroundRefresh.run()
        }
    }
}
