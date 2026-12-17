import SwiftUI

struct ContentView: View {
    @Environment(MarketStore.self) private var store
    @AppStorage(Onboarding.acceptedKey) private var onboardingAccepted = false

    var body: some View {
        TabView {
            NavigationStack { DecisionView() }
                .tabItem { Label("¿Compro?", systemImage: "checkmark.seal") }
            NavigationStack { SellView() }
                .tabItem { Label("¿Vendo?", systemImage: "chart.line.downtrend.xyaxis") }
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
                    ProgressView("Descargando dólar, liquidez y Bitcoin…")
                        .padding(20)
                        .background(M3.surfaceContainerHigh, in: RoundedRectangle(cornerRadius: M3.corner, style: .continuous))
                } else if let msg = store.errorMessage {
                    ContentUnavailableView {
                        Label("Sin datos", systemImage: "wifi.exclamationmark")
                    } description: {
                        Text(msg)
                    } actions: {
                        Button("Reintentar") { Task { await store.load() } }
                            .buttonStyle(M3FilledButtonStyle())
                            .frame(width: 200)
                    }
                    .background(M3.background)
                }
            }
        }
        .fullScreenCover(isPresented: Binding(get: { !onboardingAccepted }, set: { _ in })) {
            OnboardingView { onboardingAccepted = true }
        }
    }
}

/// Barra de herramientas común: menú (ajustes, acerca de, introducción) y refrescar.
struct CommonToolbar: ViewModifier {
    @Environment(MarketStore.self) private var store
    @AppStorage(Onboarding.acceptedKey) private var onboardingAccepted = false
    @State private var showSettings = false
    @State private var showAbout = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button { showSettings = true } label: { Label("Ajustes y avisos", systemImage: "slider.horizontal.3") }
                        Button { onboardingAccepted = false } label: { Label("Ver introducción", systemImage: "sparkles") }
                        Button { showAbout = true } label: { Label("Acerca de", systemImage: "info.circle") }
                    } label: {
                        Image(systemName: "line.3.horizontal")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if store.isLoading {
                        ProgressView()
                    } else {
                        Button { Task { await store.load() } } label: { Image(systemName: "arrow.clockwise") }
                    }
                }
            }
            .toolbarBackground(M3.background, for: .navigationBar)
            .sheet(isPresented: $showSettings) { SettingsView().environment(store) }
            .sheet(isPresented: $showAbout) { AboutView() }
    }
}

extension View {
    func commonToolbar() -> some View { modifier(CommonToolbar()) }
}
