import SwiftUI

/// Pestaña "¿Compro?": la respuesta al grano.
struct DecisionView: View {
    @Environment(MarketStore.self) private var store
    @State private var showGuide = false

    var body: some View {
        M3Screen {
            StatusBanner()
            if let result = store.result, let decision = Decision(result: result) {
                DecisionHero(decision: decision)

                M3Card(title: "Por qué", systemImage: "list.bullet.clipboard") {
                    ForEach(decision.pillars) { p in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: p.status.icon)
                                .font(.title3)
                                .foregroundStyle(p.status.color)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(p.title).font(.subheadline.weight(.semibold))
                                Text(p.detail).font(.footnote).foregroundStyle(M3.onSurfaceVariant)
                            }
                        }
                    }
                }

                M3Card(title: "Qué hacer ahora", systemImage: "arrow.forward.circle") {
                    Text(decision.nextStep).font(.callout)
                }

                if let last = result.signals.last {
                    M3Card(title: "La última vez que dijo comprar", systemImage: "clock.arrow.circlepath") {
                        InfoRow(label: "Fecha", value: Fmt.date(last.date))
                        InfoRow(label: "Precio BTC", value: Fmt.usd(last.btcPrice))
                        InfoRow(label: "Un año después",
                                value: last.return52w.map { Fmt.pct($0) } ?? "aún no ha pasado un año",
                                valueColor: (last.return52w ?? 0) >= 0 ? BuyCall.buy.color : BuyCall.wait.color)
                    }
                }

                Button { showGuide = true } label: {
                    Label("¿Cuándo es momento de comprar?", systemImage: "questionmark.circle")
                }
                .buttonStyle(M3TonalButtonStyle())

                Text("Herramienta de análisis personal basada en una correlación histórica que puede dejar de cumplirse. No es asesoramiento financiero.")
                    .font(.caption)
                    .foregroundStyle(M3.onSurfaceVariant)
                    .padding(.horizontal, 4)
            }
        }
        .navigationTitle("¿Compro?")
        .refreshable { await store.load() }
        .commonToolbar()
        .sheet(isPresented: $showGuide) { BuyingGuideView() }
    }
}

private struct DecisionHero: View {
    let decision: Decision

    var body: some View {
        let call = decision.call
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                Image(systemName: call.icon)
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 60, height: 60)
                    .background(call.color, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("¿Es momento de comprar BTC?")
                        .font(.footnote)
                        .foregroundStyle(M3.onSurfaceVariant)
                    Text(call.headline.uppercased())
                        .font(.system(.title, design: .rounded, weight: .heavy))
                        .foregroundStyle(call.color)
                        .minimumScaleFactor(0.7)
                        .lineLimit(1)
                }
            }

            Text(call.oneLiner).font(.body)

            ScoreScale(score: decision.score, threshold: decision.threshold, color: call.color)

            Text("Semana del \(Fmt.date(decision.date)) · se actualiza sola")
                .font(.caption)
                .foregroundStyle(M3.onSurfaceVariant)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(call.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(call.color.opacity(0.25), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

/// Barra 0-100 con la marca del umbral de compra.
struct ScoreScale: View {
    let score: Double
    let threshold: Double
    let color: Color
    var title = "Puntuación"
    var lowLabel = "Esperar"
    var highLabel: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.caption).foregroundStyle(M3.onSurfaceVariant)
                Spacer()
                Text("\(Int(score.rounded())) / 100").font(.caption.weight(.semibold)).monospacedDigit()
            }
            GeometryReader { geo in
                let w = geo.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(M3.surfaceContainerHigh)
                    Capsule().fill(color).frame(width: max(8, w * min(1, score / 100)))
                    Rectangle()
                        .fill(Color.primary.opacity(0.7))
                        .frame(width: 2, height: 18)
                        .offset(x: w * threshold / 100 - 1)
                }
            }
            .frame(height: 10)
            HStack {
                Text(lowLabel).font(.caption2).foregroundStyle(M3.onSurfaceVariant)
                Spacer()
                Text(highLabel ?? "Comprar desde \(Int(threshold))").font(.caption2).foregroundStyle(M3.onSurfaceVariant)
            }
        }
    }
}

/// Explicación sencilla de cuándo comprar y cuándo esperar.
struct BuyingGuideView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            M3Screen {
                M3Card(title: "La idea en una frase", systemImage: "lightbulb") {
                    Text("Los grandes suelos de Bitcoin han llegado cuando el dólar termina una subida fuerte y empieza a bajar, con BTC ya muy castigado.")
                }
                M3Card(title: "Es momento de comprar cuando…", systemImage: "checkmark.circle") {
                    step(1, "El dólar (DXY) ha subido fuerte en los últimos meses y ya ha girado a la baja: cierra semanas por debajo de su media de 13 semanas y esa media baja.")
                    step(2, "BTC ha caído mucho desde su máximo (cuanto más cerca del 70 %, mejor).")
                    step(3, "BTC cotiza cerca de su media de 200 semanas, su precio de largo plazo.")
                }
                M3Card(title: "Conviene esperar cuando…", systemImage: "hand.raised") {
                    bullet("El dólar sigue subiendo con fuerza: en 2014-15, 2018 y 2022 BTC siguió cayendo mientras duró.")
                    bullet("BTC está cerca de máximos, aunque el dólar baje: el riesgo de comprar caro es alto.")
                    bullet("BTC parece barato, pero el dólar aún no ha girado: suele quedar un último tramo de caída.")
                }
                M3Card(title: "Los cuatro veredictos", systemImage: "gauge.with.dots.needle.33percent") {
                    ForEach([BuyCall.buy, .buyGradually, .waitClose, .wait], id: \.self) { c in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: c.icon).foregroundStyle(c.color).frame(width: 24)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.headline).font(.subheadline.weight(.semibold)).foregroundStyle(c.color)
                                Text(c.oneLiner).font(.footnote).foregroundStyle(M3.onSurfaceVariant)
                            }
                        }
                    }
                }
                M3Card(title: "Cómo comprar", systemImage: "calendar") {
                    Text("Nunca todo de golpe: reparte en varias compras semanales. El modelo usa velas semanales, así que la señal de la semana en curso puede cambiar hasta el cierre del domingo.")
                }
            }
            .navigationTitle("Cuándo comprar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Entendido") { dismiss() } }
            }
        }
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(n)")
                .font(.caption.weight(.bold))
                .frame(width: 24, height: 24)
                .foregroundStyle(M3.onPrimaryContainer)
                .background(M3.primaryContainer, in: Circle())
            Text(text).font(.callout)
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "minus").foregroundStyle(M3.onSurfaceVariant).frame(width: 24)
            Text(text).font(.callout)
        }
    }
}

/// Píldora compacta con el veredicto, para otras pestañas.
struct DecisionPill: View {
    let decision: Decision

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: decision.call.icon)
            Text(decision.call.headline).fontWeight(.semibold)
            Spacer()
            Text("\(Int(decision.score.rounded()))/100").monospacedDigit()
        }
        .font(.subheadline)
        .foregroundStyle(decision.call.color)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(decision.call.color.opacity(0.12), in: Capsule())
    }
}
