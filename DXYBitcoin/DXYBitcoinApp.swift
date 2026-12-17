import SwiftUI
import UserNotifications

@main
struct DXYBitcoinApp: App {
    @State private var store = MarketStore()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .tint(M3.primary)
                .task { await store.load() }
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
                BackgroundRefresh.schedule()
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
