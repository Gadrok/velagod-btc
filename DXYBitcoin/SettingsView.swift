import SwiftUI
import UserNotifications

struct SettingsView: View {
    @Environment(MarketStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var draft = EngineParams()
    @State private var notifStatus: UNAuthorizationStatus = .notDetermined
    @State private var testSent = false

    var body: some View {
        NavigationStack {
            Form {
                notificationsSection

                Section {
                    VStack(alignment: .leading) {
                        Text("Dólar \"sube fuerte\": \(Fmt.pct(draft.strongDollarThreshold, signed: false)) en 26 semanas")
                        Slider(value: $draft.strongDollarThreshold, in: 0.02...0.10, step: 0.005)
                    }
                    VStack(alignment: .leading) {
                        Text("Umbral de compra: \(Int(draft.buyThreshold)) puntos")
                        Slider(value: $draft.buyThreshold, in: 40...85, step: 1)
                    }
                    VStack(alignment: .leading) {
                        Text("Umbral de venta: \(Int(draft.sellThreshold)) puntos")
                        Slider(value: $draft.sellThreshold, in: 40...85, step: 1)
                    }
                } header: {
                    Text("Parámetros")
                } footer: {
                    Text("Un umbral de dólar más bajo marca más bandas rojas. Un umbral de compra más alto da menos señales y más tardías, pero más selectivas. Un umbral de venta más bajo vende antes (más seguro, pero puede dejar subida por el camino); más alto, espera a más euforia.")
                }

                Section("Cómo se calcula la puntuación") {
                    explanation("Giro del dólar (35)", "DXY bajo su media de 13 semanas, con la media bajando, tras un rally fuerte en los últimos 9 meses. Suma más cuanto más se aleja el DXY de su máximo anual. Si el dólar sigue apretando, 0.")
                    explanation("Caída de BTC desde máximos (30)", "Proporcional hasta un 70 % de caída, la profundidad típica de los suelos de 2015, 2018 y 2022.")
                    explanation("Valoración (20)", "Precio frente a la media de 200 semanas: completo en 1x o menos, cero en 2x o más.")
                    explanation("Castigo reciente (15)", "Caída de BTC en 26 semanas; completo con un 40 % o más.")
                }

                Section("Cómo se calcula la puntuación de venta") {
                    explanation("Liquidez (35)", "Dólar (20): sube con fuerza, 20; firme, 14; neutral, 7; bajando, 0. Liquidez neta de la Fed (15): balance menos cuenta del Tesoro y repos inversos; completo si cae un 5 % o más en 13 semanas, cero si sube un 2 % o más. Sin datos de la Fed, el dólar puntúa sobre 35.")
                    explanation("Valoración (30)", "Precio frente a la media de 200 semanas: cero en 1,5x, completo en 2,8x o más.")
                    explanation("Cerca de máximos (15)", "Completo a un 5 % o menos del máximo histórico; cero a un 25 % o más.")
                    explanation("Euforia (20)", "Subida de BTC en 26 semanas: cero con un 20 %, completo con un 100 % o más.")
                    explanation("Precio de venta recomendado", "El precio al que la puntuación de venta llegaría al umbral (primer tramo), al umbral + 10 (segundo) y al umbral + 20 (tercero), con el dólar y la liquidez de esta semana.")
                }

                Section {
                    Button("Restablecer valores por defecto") { draft = EngineParams() }
                }
            }
            .navigationTitle("Ajustes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Aplicar") {
                        store.updateParams(draft)
                        dismiss()
                    }
                }
            }
            .onAppear { draft = store.params }
            .task { notifStatus = await SignalNotifier.authorizationStatus() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { notifStatus = await SignalNotifier.authorizationStatus() } }
            }
            .scrollContentBackground(.hidden)
            .background(M3.background)
        }
    }

    // MARK: - Avisos

    private var notificationsSection: some View {
        Section {
            HStack {
                Label("Permiso", systemImage: "bell")
                Spacer()
                Text(statusText).foregroundStyle(statusColor).fontWeight(.medium)
            }
            switch notifStatus {
            case .notDetermined:
                Button("Activar avisos") {
                    Task {
                        _ = await SignalNotifier.requestPermission()
                        notifStatus = await SignalNotifier.authorizationStatus()
                    }
                }
            case .denied:
                Button("Abrir Ajustes del iPhone") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                }
            default:
                Button {
                    Task { await SignalNotifier.sendTest(); testSent = true }
                } label: {
                    Label(testSent ? "Enviado: llegará en 5 segundos" : "Enviar aviso de prueba",
                          systemImage: testSent ? "checkmark" : "paperplane")
                }
                .disabled(testSent)
            }
            if let last = SignalNotifier.lastSent {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Último aviso").font(.caption).foregroundStyle(.secondary)
                    Text(last.title).font(.subheadline)
                    Text(last.date.formatted(.relative(presentation: .named))).font(.caption).foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Avisos")
        } footer: {
            Text("Recibirás un aviso cuando BTC entre o salga de la zona de compra o de venta, cuando se acerque a ellas o cuando el dólar gire tras su rally. Cada tipo de aviso se envía como mucho una vez cada 3 días. Para que lleguen con la app cerrada, activa también Ajustes del iPhone › General › Actualización en segundo plano.")
        }
    }

    private var statusText: String {
        switch notifStatus {
        case .authorized, .provisional, .ephemeral: return "Activados"
        case .denied: return "Desactivados"
        default: return "Sin decidir"
        }
    }

    private var statusColor: Color {
        switch notifStatus {
        case .authorized, .provisional, .ephemeral: return BuyCall.buy.color
        case .denied: return BuyCall.wait.color
        default: return .secondary
        }
    }

    private func explanation(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline.weight(.semibold))
            Text(body).font(.caption).foregroundStyle(.secondary)
        }
    }
}
