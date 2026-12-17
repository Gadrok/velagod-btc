import SwiftUI

struct SettingsView: View {
    @Environment(MarketStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var draft = EngineParams()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading) {
                        Text("Dólar \"sube fuerte\": \(Fmt.pct(draft.strongDollarThreshold, signed: false)) en 26 semanas")
                        Slider(value: $draft.strongDollarThreshold, in: 0.02...0.10, step: 0.005)
                    }
                    VStack(alignment: .leading) {
                        Text("Umbral de compra: \(Int(draft.buyThreshold)) puntos")
                        Slider(value: $draft.buyThreshold, in: 40...85, step: 1)
                    }
                } header: {
                    Text("Parámetros")
                } footer: {
                    Text("Un umbral de dólar más bajo marca más bandas rojas. Un umbral de compra más alto da menos señales y más tardías, pero más selectivas.")
                }

                Section("Cómo se calcula la puntuación") {
                    explanation("Giro del dólar (35)", "DXY bajo su media de 13 semanas, con la media bajando, tras un rally fuerte en los últimos 9 meses. Suma más cuanto más se aleja el DXY de su máximo anual. Si el dólar sigue apretando, 0.")
                    explanation("Caída de BTC desde máximos (30)", "Proporcional hasta un 70 % de caída, la profundidad típica de los suelos de 2015, 2018 y 2022.")
                    explanation("Valoración (20)", "Precio frente a la media de 200 semanas: completo en 1x o menos, cero en 2x o más.")
                    explanation("Castigo reciente (15)", "Caída de BTC en 26 semanas; completo con un 40 % o más.")
                }

                Section {
                    Button("Restablecer valores por defecto") { draft = EngineParams() }
                }
            }
            .navigationTitle("Ajustes del modelo")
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
        }
    }

    private func explanation(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline.weight(.semibold))
            Text(body).font(.caption).foregroundStyle(.secondary)
        }
    }
}
