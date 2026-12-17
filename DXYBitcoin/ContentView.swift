import SwiftUI

struct ContentView: View {
    @Environment(MarketStore.self) private var store

    var body: some View {
        TabView {
            NavigationStack { SignalView() }
                .tabItem { Label("Señal", systemImage: "scope") }
            NavigationStack { ChartsView() }
                .tabItem { Label("Gráficos", systemImage: "chart.xyaxis.line") }
            NavigationStack { HistoryView() }
                .tabItem { Label("Histórico", systemImage: "clock.arrow.circlepath") }
        }
        .overlay {
            if store.result == nil {
                if store.isLoading {
                    ProgressView("Descargando DXY y Bitcoin…")
                        .padding()
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                } else if let msg = store.errorMessage {
                    ContentUnavailableView {
                        Label("Sin datos", systemImage: "wifi.exclamationmark")
                    } description: {
                        Text(msg)
                    } actions: {
                        Button("Reintentar") { Task { await store.load() } }
                            .buttonStyle(.borderedProminent)
                    }
                    .background(Color(.systemBackground))
                }
            }
        }
    }
}

/// Barra de herramientas común: refrescar y ajustes.
struct CommonToolbar: ViewModifier {
    @Environment(MarketStore.self) private var store
    @State private var showSettings = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showSettings = true } label: { Image(systemName: "slider.horizontal.3") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if store.isLoading {
                        ProgressView()
                    } else {
                        Button { Task { await store.load() } } label: { Image(systemName: "arrow.clockwise") }
                    }
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView().environment(store) }
    }
}

extension View {
    func commonToolbar() -> some View { modifier(CommonToolbar()) }
}
