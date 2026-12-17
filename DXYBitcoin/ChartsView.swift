import SwiftUI
import Charts

enum ChartRange: String, CaseIterable, Identifiable {
    case all = "Todo", y10 = "10 años", y5 = "5 años", y2 = "2 años"
    var id: String { rawValue }
    var years: Int? {
        switch self {
        case .all: return nil
        case .y10: return 10
        case .y5: return 5
        case .y2: return 2
        }
    }
}

struct ChartsView: View {
    @Environment(MarketStore.self) private var store
    @State private var range: ChartRange = .all
    @State private var selection: Date?

    var body: some View {
        ScrollView {
            if let result = store.result, !result.rows.isEmpty {
                let rows = visibleRows(result.rows)
                let domain = xDomain(rows)
                let segments = visibleSegments(result.segments, in: domain)
                let signals = result.signals.filter { domain.contains($0.date) }
                let sellSignals = result.sellSignals.filter { domain.contains($0.date) }
                let hasLiquidity = rows.contains { $0.netLiquidity != nil }
                let selected = nearestRow(rows)

                VStack(alignment: .leading, spacing: 12) {
                    if let decision = Decision(result: result) {
                        DecisionPill(decision: decision)
                    }
                    if let sell = SellDecision(result: result) {
                        SellPill(decision: sell)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(ChartRange.allCases) { r in
                                M3Chip(title: r.rawValue, selected: range == r) { range = r }
                            }
                        }
                    }

                    LegendView()

                    SelectionHeader(row: selected ?? rows.last)

                    ChartCard(title: "Índice dólar (DXY)") {
                        dxyChart(rows: rows, segments: segments, domain: domain, selected: selected)
                    }
                    ChartCard(title: "Bitcoin (USD, escala log)") {
                        btcChart(rows: rows, segments: segments, signals: signals, sellSignals: sellSignals,
                                 domain: domain, selected: selected)
                    }
                    if hasLiquidity {
                        ChartCard(title: "Liquidez neta de la Fed (billones de $)") {
                            liquidityChart(rows: rows, segments: segments, domain: domain, selected: selected)
                        }
                    }
                    ChartCard(title: "Puntuación de compra y de venta (0 a 100)") {
                        scoreChart(rows: rows, segments: segments, domain: domain,
                                   threshold: result.params.buyThreshold,
                                   sellThreshold: result.params.sellThreshold, selected: selected)
                    }

                    Text("Velas semanales. Bandas rojas: el DXY sube más de un \(Fmt.pct(result.params.strongDollarThreshold, signed: false)) en 26 semanas y BTC cae. Grises: el dólar sube fuerte y BTC sube. Triángulos verdes: señales de compra; rojos hacia abajo: señales de venta. Liquidez neta: balance de la Fed menos cuenta del Tesoro y repos inversos. Mantén pulsado un gráfico para ver valores.")
                        .font(.caption)
                        .foregroundStyle(M3.onSurfaceVariant)
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
        }
        .background(M3.background.ignoresSafeArea())
        .navigationTitle("Gráficos")
        .commonToolbar()
    }

    // MARK: - Gráficos

    private func dxyChart(rows: [AnalysisRow], segments: [RegimeSegment], domain: ClosedRange<Date>, selected: AnalysisRow?) -> some View {
        let values = rows.map(\.dxy)
        let lo = (values.min() ?? 70) - 2
        let hi = (values.max() ?? 120) + 2
        return Chart {
            ForEach(segments) { seg in
                RectangleMark(xStart: .value("Inicio", seg.start), xEnd: .value("Fin", seg.end))
                    .foregroundStyle(seg.regime.color)
            }
            ForEach(rows) { r in
                LineMark(x: .value("Fecha", r.date), y: .value("DXY", r.dxy), series: .value("Serie", "DXY"))
                    .foregroundStyle(Palette.dxy)
                    .lineStyle(StrokeStyle(lineWidth: 1.5))
            }
            if let s = selected {
                RuleMark(x: .value("Fecha", s.date)).foregroundStyle(Color.secondary.opacity(0.6))
                PointMark(x: .value("Fecha", s.date), y: .value("DXY", s.dxy)).foregroundStyle(Palette.dxy)
            }
        }
        .chartXScale(domain: domain)
        .chartYScale(domain: lo...hi)
        .chartXSelection(value: $selection)
        .chartPlotStyle { $0.clipped() }
        .frame(height: 190)
    }

    private func btcChart(rows: [AnalysisRow], segments: [RegimeSegment], signals: [BuySignal], sellSignals: [SellSignal], domain: ClosedRange<Date>, selected: AnalysisRow?) -> some View {
        let values = rows.map(\.btc)
        let lo = (values.min() ?? 100) * 0.8
        let hi = (values.max() ?? 100_000) * 1.25
        let ticks = logTicks(lo: lo, hi: hi)
        return Chart {
            ForEach(segments) { seg in
                RectangleMark(xStart: .value("Inicio", seg.start), xEnd: .value("Fin", seg.end))
                    .foregroundStyle(seg.regime.color)
            }
            ForEach(rows) { r in
                LineMark(x: .value("Fecha", r.date), y: .value("BTC", r.btc), series: .value("Serie", "BTC"))
                    .foregroundStyle(Palette.btc)
                    .lineStyle(StrokeStyle(lineWidth: 1.5))
            }
            ForEach(signals) { s in
                PointMark(x: .value("Fecha", s.date), y: .value("BTC", s.btcPrice))
                    .symbol(.triangle)
                    .symbolSize(90)
                    .foregroundStyle(Palette.buy)
            }
            ForEach(sellSignals) { s in
                PointMark(x: .value("Fecha", s.date), y: .value("BTC", s.btcPrice))
                    .symbol {
                        Image(systemName: "arrowtriangle.down.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(Palette.sell)
                    }
            }
            if let s = selected {
                RuleMark(x: .value("Fecha", s.date)).foregroundStyle(Color.secondary.opacity(0.6))
                PointMark(x: .value("Fecha", s.date), y: .value("BTC", s.btc)).foregroundStyle(Palette.btc)
            }
        }
        .chartXScale(domain: domain)
        .chartYScale(domain: lo...hi, type: .log)
        .chartYAxis {
            AxisMarks(values: ticks) { v in
                AxisGridLine()
                AxisValueLabel {
                    if let d = v.as(Double.self) { Text(Fmt.shortBTC(d)) }
                }
            }
        }
        .chartXSelection(value: $selection)
        .chartPlotStyle { $0.clipped() }
        .frame(height: 220)
    }

    private func liquidityChart(rows: [AnalysisRow], segments: [RegimeSegment], domain: ClosedRange<Date>, selected: AnalysisRow?) -> some View {
        let points = rows.filter { $0.netLiquidity != nil }
        let values = points.compactMap(\.netLiquidity).map { $0 / 1_000 }
        let lo = (values.min() ?? 0) * 0.95
        let hi = (values.max() ?? 10) * 1.05
        return Chart {
            ForEach(segments) { seg in
                RectangleMark(xStart: .value("Inicio", seg.start), xEnd: .value("Fin", seg.end))
                    .foregroundStyle(seg.regime.color)
            }
            ForEach(points) { r in
                LineMark(x: .value("Fecha", r.date), y: .value("Liquidez", (r.netLiquidity ?? 0) / 1_000),
                         series: .value("Serie", "Liquidez"))
                    .foregroundStyle(Palette.liquidity)
                    .lineStyle(StrokeStyle(lineWidth: 1.5))
            }
            if let s = selected {
                RuleMark(x: .value("Fecha", s.date)).foregroundStyle(Color.secondary.opacity(0.6))
            }
        }
        .chartXScale(domain: domain)
        .chartYScale(domain: lo...max(hi, lo + 0.1))
        .chartXSelection(value: $selection)
        .chartPlotStyle { $0.clipped() }
        .frame(height: 160)
    }

    private func scoreChart(rows: [AnalysisRow], segments: [RegimeSegment], domain: ClosedRange<Date>, threshold: Double, sellThreshold: Double, selected: AnalysisRow?) -> some View {
        let scored = rows.filter { $0.score != nil }
        return Chart {
            ForEach(segments) { seg in
                RectangleMark(xStart: .value("Inicio", seg.start), xEnd: .value("Fin", seg.end))
                    .foregroundStyle(seg.regime.color)
            }
            ForEach(scored) { r in
                AreaMark(x: .value("Fecha", r.date), y: .value("Puntuación", r.score ?? 0))
                    .foregroundStyle(Palette.buy.opacity(0.18))
                LineMark(x: .value("Fecha", r.date), y: .value("Puntuación", r.score ?? 0), series: .value("Serie", "Score"))
                    .foregroundStyle(Palette.buy)
                    .lineStyle(StrokeStyle(lineWidth: 1.2))
            }
            ForEach(scored) { r in
                LineMark(x: .value("Fecha", r.date), y: .value("Venta", r.sellScore ?? 0), series: .value("Serie", "Venta"))
                    .foregroundStyle(Palette.sell)
                    .lineStyle(StrokeStyle(lineWidth: 1.2))
            }
            RuleMark(y: .value("Umbral venta", sellThreshold))
                .foregroundStyle(Palette.sell.opacity(0.8))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 3]))
                .annotation(position: .top, alignment: .trailing) {
                    Text("Venta ≥ \(Int(sellThreshold))").font(.caption2).foregroundStyle(Palette.sell)
                }
            RuleMark(y: .value("Umbral", threshold))
                .foregroundStyle(.green.opacity(0.8))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .annotation(position: .top, alignment: .leading) {
                    Text("Compra ≥ \(Int(threshold))").font(.caption2).foregroundStyle(.green)
                }
            if let s = selected {
                RuleMark(x: .value("Fecha", s.date)).foregroundStyle(Color.secondary.opacity(0.6))
            }
        }
        .chartXScale(domain: domain)
        .chartYScale(domain: 0...100)
        .chartXSelection(value: $selection)
        .chartPlotStyle { $0.clipped() }
        .frame(height: 150)
    }

    // MARK: - Datos visibles

    private func visibleRows(_ rows: [AnalysisRow]) -> [AnalysisRow] {
        guard let years = range.years, let last = rows.last?.date,
              let from = Calendar.current.date(byAdding: .year, value: -years, to: last) else { return rows }
        return rows.filter { $0.date >= from }
    }

    private func xDomain(_ rows: [AnalysisRow]) -> ClosedRange<Date> {
        let first = rows.first?.date ?? Date()
        let last = (rows.last?.date ?? Date()).addingTimeInterval(7 * 86_400)
        return first...max(last, first.addingTimeInterval(86_400))
    }

    private func visibleSegments(_ segs: [RegimeSegment], in domain: ClosedRange<Date>) -> [RegimeSegment] {
        segs.compactMap { s in
            guard s.end > domain.lowerBound, s.start < domain.upperBound else { return nil }
            return RegimeSegment(start: max(s.start, domain.lowerBound),
                                 end: min(s.end, domain.upperBound),
                                 regime: s.regime)
        }
    }

    private func nearestRow(_ rows: [AnalysisRow]) -> AnalysisRow? {
        guard let sel = selection else { return nil }
        return rows.min(by: { abs($0.date.timeIntervalSince(sel)) < abs($1.date.timeIntervalSince(sel)) })
    }

    private func logTicks(lo: Double, hi: Double) -> [Double] {
        var all: [Double] = []
        var decade = 1.0
        while decade <= 10_000_000 {
            for m in [1.0, 2.0, 5.0] {
                let v = m * decade
                if v >= lo && v <= hi { all.append(v) }
            }
            decade *= 10
        }
        if all.count > 7 {
            return all.filter { v in
                let l = log10(v)
                return abs(l - l.rounded()) < 1e-9
            }
        }
        if all.count >= 2 { return all }
        // Rango estrecho: 4 marcas repartidas en escala logarítmica, redondeadas a 2 cifras.
        return (0..<4).map { k in
            let v = lo * pow(hi / lo, (Double(k) + 0.5) / 4)
            let mag = pow(10, floor(log10(v)) - 1)
            return (v / mag).rounded() * mag
        }
    }
}

// MARK: - Componentes

private struct ChartCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(M3.primary)
            content
        }
        .padding(16)
        .background(M3.surfaceContainer, in: RoundedRectangle(cornerRadius: M3.corner, style: .continuous))
    }
}

private struct LegendView: View {
    var body: some View {
        HStack(spacing: 14) {
            swatch(Palette.dxy, "DXY")
            swatch(Palette.btc, "BTC")
            swatch(Palette.liquidity, "Liquidez")
            swatch(Regime.dollarUpBTCDown.color, "$ ↑ y BTC ↓")
            swatch(Regime.dollarUpBTCUp.color, "$ ↑ y BTC ↑")
        }
        .font(.caption2)
    }

    private func swatch(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2).fill(c).frame(width: 12, height: 10)
            Text(t)
        }
    }
}

private struct SelectionHeader: View {
    let row: AnalysisRow?

    var body: some View {
        if let r = row {
            HStack {
                VStack(alignment: .leading) {
                    Text(Fmt.date(r.date)).font(.caption).foregroundStyle(.secondary)
                    Text("BTC \(Fmt.usd(r.btc))").font(.headline).foregroundStyle(Palette.btc)
                }
                Spacer()
                VStack(alignment: .trailing) {
                    Text("DXY \(Fmt.num(r.dxy))").font(.subheadline).foregroundStyle(Palette.dxy)
                    if let s = r.score {
                        Text("Compra \(Int(s.rounded()))").font(.subheadline).foregroundStyle(Palette.buy)
                    }
                    if let s = r.sellScore {
                        Text("Venta \(Int(s.rounded()))").font(.subheadline).foregroundStyle(Palette.sell)
                    }
                }
            }
            .monospacedDigit()
            .padding(.horizontal, 4)
        }
    }
}
