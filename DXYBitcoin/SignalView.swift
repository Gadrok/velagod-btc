import SwiftUI

struct SignalView: View {
    @Environment(MarketStore.self) private var store

    var body: some View {
        List {
            if !store.isOnline {
                Label("Sin conexión a Internet. Se actualizará sola al volver la conexión.", systemImage: "wifi.slash")
                    .font(.footnote)
                    .foregroundStyle(.orange)
            } else if let msg = store.errorMessage, store.result != nil {
                Label(msg, systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }
            if let result = store.result, let row = result.latest, let comps = row.components {
                let verdict = Verdict(score: comps.total, buyThreshold: result.params.buyThreshold)

                Section {
                    ScoreHeader(score: comps.total, verdict: verdict, state: comps.dollarState, date: row.date)
                        .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16))
                }

                Section("Qué hacer") {
                    Text(actionPlan(verdict: verdict, comps: comps, row: row))
                        .font(.callout)
                }

                Section {
                    ForEach(triggers(row: row), id: \.title) { t in
                        TriggerRow(trigger: t)
                    }
                } header: {
                    Text("Gatillos del patrón")
                } footer: {
                    Text("El patrón del gráfico: compra cuando el dólar termina una subida fuerte y gira, con BTC ya castigado.")
                }

                Section("Desglose de la puntuación") {
                    ComponentBar(title: "Giro del dólar", value: comps.dollarTurn, max: ScoreComponents.maxDollarTurn, color: Palette.dxy)
                    ComponentBar(title: "Caída de BTC desde máximos", value: comps.drawdown, max: ScoreComponents.maxDrawdown, color: Palette.btc)
                    ComponentBar(title: "Valoración (media 200 semanas)", value: comps.valuation, max: ScoreComponents.maxValuation, color: .purple)
                    ComponentBar(title: "Castigo en 26 semanas", value: comps.momentum, max: ScoreComponents.maxMomentum, color: .teal)
                }

                Section("Mercado") {
                    LabeledContent("Bitcoin", value: Fmt.usd(row.btc))
                    LabeledContent("DXY", value: Fmt.num(row.dxy))
                    LabeledContent("DXY en 26 semanas", value: Fmt.pct(row.dxyChange26w))
                    LabeledContent("BTC en 26 semanas", value: Fmt.pct(row.btcChange26w))
                    LabeledContent("BTC bajo su máximo", value: Fmt.pct(-row.btcDrawdown))
                    if let c = result.correlation52w {
                        LabeledContent("Correlación DXY/BTC (52 s)", value: Fmt.num(c))
                    }
                    if let d = store.lastUpdated {
                        LabeledContent("Actualizado", value: d.formatted(.relative(presentation: .named)))
                    }
                }

                Section {
                    Text("Herramienta de análisis personal basada en una correlación histórica, que puede dejar de cumplirse. No es asesoramiento financiero. Datos semanales de Yahoo Finance (DX-Y.NYB y BTC-USD); la última semana está en curso.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Punto de compra BTC")
        .refreshable { await store.load() }
        .commonToolbar()
    }

    // MARK: - Texto de la recomendación

    private func actionPlan(verdict: Verdict, comps: ScoreComponents, row: AnalysisRow) -> String {
        let level = row.dxySMA13.map { Fmt.num($0) } ?? "su media"
        switch verdict {
        case .strongBuy:
            return "Coinciden el giro del dólar y un BTC muy castigado: es la configuración de los suelos de 2015, 2018-19 y 2022. Zona para comprar con decisión, mejor por tramos (por ejemplo, 3 o 4 compras semanales) que de una vez."
        case .accumulate:
            return "Zona de acumulación. Compras escalonadas y moderadas; reforzar si el DXY sigue alejándose de su máximo de 52 semanas."
        case .neutral:
            if comps.dollarState == .squeezing || comps.dollarState == .firm {
                return "BTC empieza a estar barato, pero el dólar sigue fuerte. Históricamente el suelo llega después del giro del DXY: esperar a un cierre semanal del DXY por debajo de \(level) con su media bajando. Como mucho, compras pequeñas de tanteo."
            }
            return "Sin ventaja clara. Vigilar: la señal se activa si BTC cae más o si el dólar confirma el giro."
        case .wait:
            if comps.dollarState == .squeezing {
                return "El dólar aprieta (banda roja del gráfico). En los ciclos anteriores BTC siguió cayendo mientras duró. No comprar todavía: el primer aviso será un cierre semanal del DXY por debajo de \(level)."
            }
            return "BTC no está en zona de suelo según este modelo. Esperar."
        }
    }

    private func triggers(row: AnalysisRow) -> [Trigger] {
        var list: [Trigger] = []
        list.append(Trigger(
            title: "Rally fuerte del dólar en los últimos 9 meses",
            detail: "DXY 26 s: \(Fmt.pct(row.dxyChange26w)). Prepara el escenario del giro.",
            ok: row.recentDollarRally))
        if let sma = row.dxySMA13 {
            let below = row.dxy < sma
            list.append(Trigger(
                title: "DXY por debajo de su media de 13 semanas",
                detail: below
                    ? "DXY \(Fmt.num(row.dxy)) < media \(Fmt.num(sma))."
                    : "Necesita cerrar la semana por debajo de \(Fmt.num(sma)) (ahora \(Fmt.num(row.dxy)), \(Fmt.pct(sma / row.dxy - 1)))",
                ok: below))
        }
        list.append(Trigger(
            title: "Media de 13 semanas del DXY bajando",
            detail: row.dxySMA13Falling ? "Pendiente negativa: el giro se confirma." : "Todavía sube o está plana.",
            ok: row.dxySMA13Falling))
        list.append(Trigger(
            title: "BTC al menos un 50 % bajo máximos",
            detail: "Ahora \(Fmt.pct(-row.btcDrawdown)) desde \(Fmt.usd(row.btcATH)). Precio al −50 %: \(Fmt.usd(row.btcATH * 0.5)).",
            ok: row.btcDrawdown >= 0.5))
        if let long = row.btcLongSMA {
            list.append(Trigger(
                title: "BTC cerca de su media de 200 semanas",
                detail: "Media \(Fmt.usd(long)); zona ≤ 1,2x: \(Fmt.usd(long * 1.2)). Ahora \(Fmt.num(row.btc / long))x.",
                ok: row.btc <= long * 1.2))
        }
        return list
    }
}

struct Trigger {
    let title: String
    let detail: String
    let ok: Bool
}

private struct TriggerRow: View {
    let trigger: Trigger
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: trigger.ok ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(trigger.ok ? .green : .secondary)
                .font(.title3)
            VStack(alignment: .leading, spacing: 2) {
                Text(trigger.title).font(.subheadline.weight(.semibold))
                Text(trigger.detail).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

private struct ScoreHeader: View {
    let score: Double
    let verdict: Verdict
    let state: DollarState
    let date: Date

    var body: some View {
        HStack(spacing: 20) {
            ZStack {
                Circle().stroke(Color.secondary.opacity(0.2), lineWidth: 12)
                Circle()
                    .trim(from: 0, to: score / 100)
                    .stroke(verdict.color, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text("\(Int(score.rounded()))").font(.system(size: 34, weight: .bold, design: .rounded))
                    Text("/ 100").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .frame(width: 110, height: 110)

            VStack(alignment: .leading, spacing: 6) {
                Text(verdict.title)
                    .font(.title2.bold())
                    .foregroundStyle(verdict.color)
                Label(state.title, systemImage: "dollarsign.arrow.circlepath")
                    .font(.subheadline)
                Text("Semana del \(Fmt.date(date))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct ComponentBar: View {
    let title: String
    let value: Double
    let max: Double
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.subheadline)
                Spacer()
                Text("\(Fmt.num(value, 0)) / \(Fmt.num(max, 0))")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            ProgressView(value: value, total: max).tint(color)
        }
    }
}
