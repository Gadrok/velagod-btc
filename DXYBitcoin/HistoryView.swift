import SwiftUI

struct HistoryView: View {
    @Environment(MarketStore.self) private var store

    var body: some View {
        M3Screen {
            if let result = store.result {
                let signals = result.signals
                let r52 = signals.compactMap(\.return52w)

                M3Card(title: "Resumen del backtest", systemImage: "chart.line.uptrend.xyaxis") {
                    InfoRow(label: "Señales históricas", value: "\(signals.count)")
                    if !r52.isEmpty {
                        let wins = r52.filter { $0 > 0 }.count
                        InfoRow(label: "En positivo a 52 semanas", value: "\(wins) de \(r52.count)")
                        InfoRow(label: "Rentabilidad media a 52 s", value: Fmt.pct(r52.reduce(0, +) / Double(r52.count)))
                        InfoRow(label: "Mediana a 52 s", value: Fmt.pct(median(r52)))
                    }
                    Text("Señal: primera semana en que la puntuación supera \(Int(result.params.buyThreshold)), con al menos 26 semanas entre señales. Es un ajuste sobre datos pasados (pocos ciclos): úsalo como contexto, no como garantía.")
                        .font(.caption)
                        .foregroundStyle(M3.onSurfaceVariant)
                }

                Text("Señales, más recientes primero")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(M3.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)
                    .padding(.top, 4)
                if signals.isEmpty {
                    M3Card { Text("Ninguna con los ajustes actuales.").foregroundStyle(M3.onSurfaceVariant) }
                }
                ForEach(signals.reversed()) { s in
                    M3Card { SignalRow(signal: s) }
                }
            }
        }
        .navigationTitle("Histórico")
        .commonToolbar()
    }

    private func median(_ v: [Double]) -> Double? {
        guard !v.isEmpty else { return nil }
        let s = v.sorted()
        return s.count % 2 == 1 ? s[s.count / 2] : (s[s.count / 2 - 1] + s[s.count / 2]) / 2
    }
}

private struct SignalRow: View {
    let signal: BuySignal

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "arrowtriangle.up.fill").foregroundStyle(Palette.buy)
                Text(Fmt.date(signal.date)).font(.headline)
                Spacer()
                Text("Punt. \(Int(signal.score.rounded()))")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Palette.buy.opacity(0.15), in: Capsule())
            }
            HStack {
                Text("BTC \(Fmt.usd(signal.btcPrice))")
                Spacer()
                Text("DXY \(Fmt.num(signal.dxy))").foregroundStyle(.secondary)
            }
            .font(.subheadline)
            HStack(spacing: 16) {
                metric("26 s", signal.return26w)
                metric("52 s", signal.return52w)
                if let m = signal.minPriceNext52w {
                    metric("Peor caída después", m / signal.btcPrice - 1)
                }
            }
            .font(.caption)
        }
        .monospacedDigit()
    }

    private func metric(_ title: String, _ v: Double?) -> some View {
        VStack(alignment: .leading) {
            Text(title).foregroundStyle(.secondary)
            Text(v == nil ? "pendiente" : Fmt.pct(v))
                .foregroundStyle(v.map { $0 >= 0 ? BuyCall.buy.color : BuyCall.wait.color } ?? M3.onSurfaceVariant)
                .fontWeight(.semibold)
        }
    }
}
