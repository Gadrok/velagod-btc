import SwiftUI

/// Pestaña "¿Vendo?": si conviene recoger beneficios y a qué precio.
struct SellView: View {
    @Environment(MarketStore.self) private var store

    var body: some View {
        M3Screen {
            StatusBanner()
            if let result = store.result, let decision = SellDecision(result: result) {
                SellHero(decision: decision)

                M3Card(title: "Precios de venta recomendados", systemImage: "target") {
                    ForEach(decision.tranches) { t in
                        TrancheRow(tranche: t, current: decision.price)
                    }
                    if let stop = decision.trendStop {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "shield.lefthalf.filled")
                                .foregroundStyle(SellCall.sell.color)
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Protección: \(Fmt.usd(stop))").font(.subheadline.weight(.semibold))
                                Text("Media de 20 semanas. Si BTC cierra una semana por debajo estando en zona de venta, vende el siguiente tramo sin esperar al precio.")
                                    .font(.caption).foregroundStyle(M3.onSurfaceVariant)
                            }
                        }
                    }
                    Text("Precios calculados con el dólar y la liquidez de esta semana: se recalculan solos cada semana. El 25 % restante se mantiene como posición de largo plazo.")
                        .font(.caption)
                        .foregroundStyle(M3.onSurfaceVariant)
                }

                M3Card(title: "Por qué", systemImage: "list.bullet.clipboard") {
                    ForEach(decision.pillars) { p in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: p.status.sellIcon)
                                .font(.title3)
                                .foregroundStyle(p.status.sellColor)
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

                M3Card(title: "Señales de techo", systemImage: "checklist") {
                    ForEach(decision.triggers, id: \.title) { t in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: t.ok ? "exclamationmark.circle.fill" : "circle")
                                .foregroundStyle(t.ok ? SellCall.sell.color : M3.onSurfaceVariant)
                                .font(.title3)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(t.title).font(.subheadline.weight(.semibold))
                                Text(t.detail).font(.caption).foregroundStyle(M3.onSurfaceVariant)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }

                if let row = result.latest, let sell = row.sell {
                    M3Card(title: "Desglose de la puntuación de venta", systemImage: "chart.bar.xaxis") {
                        SellComponentBar(title: decision.usesLiquidity ? "Liquidez (dólar y Fed)" : "Liquidez (solo dólar)",
                                         value: sell.liquidity, max: SellComponents.maxLiquidity, color: Palette.liquidity)
                        SellComponentBar(title: "Valoración (media 200 semanas)", value: sell.valuation,
                                         max: SellComponents.maxValuation, color: .purple)
                        SellComponentBar(title: "Cerca de máximos", value: sell.nearATH,
                                         max: SellComponents.maxNearATH, color: Palette.btc)
                        SellComponentBar(title: "Euforia en 26 semanas", value: sell.euphoria,
                                         max: SellComponents.maxEuphoria, color: Palette.sell)
                    }
                }

                if let last = result.sellSignals.last {
                    M3Card(title: "La última vez que dijo vender", systemImage: "clock.arrow.circlepath") {
                        InfoRow(label: "Fecha", value: Fmt.date(last.date))
                        InfoRow(label: "Precio BTC", value: Fmt.usd(last.btcPrice))
                        InfoRow(label: "Un año después",
                                value: last.return52w.map { Fmt.pct($0) } ?? "aún no ha pasado un año",
                                valueColor: (last.return52w ?? 0) <= 0 ? BuyCall.buy.color : BuyCall.wait.color)
                    }
                }

                Text("Vender por tramos reduce el riesgo de equivocarse de techo. Herramienta de análisis personal basada en relaciones históricas (pocos ciclos) que pueden dejar de cumplirse. No es asesoramiento financiero.")
                    .font(.caption)
                    .foregroundStyle(M3.onSurfaceVariant)
                    .padding(.horizontal, 4)
            }
        }
        .navigationTitle("¿Vendo?")
        .refreshable { await store.load() }
        .commonToolbar()
    }
}

private struct SellHero: View {
    let decision: SellDecision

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
                    Text("¿Es momento de vender BTC?")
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

            if let target = decision.recommendedPrice {
                HStack(alignment: .firstTextBaseline) {
                    Text("Precio de venta recomendado").font(.subheadline)
                    Spacer()
                    Text(Fmt.usd(target))
                        .font(.system(.title3, design: .rounded, weight: .bold))
                        .monospacedDigit()
                }
                Text("BTC ahora \(Fmt.usd(decision.price)) · faltan \(Fmt.pct(target / decision.price - 1))")
                    .font(.caption)
                    .foregroundStyle(M3.onSurfaceVariant)
            }

            ScoreScale(score: decision.score, threshold: decision.threshold, color: call.color,
                       title: "Puntuación de venta", lowLabel: "Mantener",
                       highLabel: "Vender desde \(Int(decision.threshold))")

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

private struct TrancheRow: View {
    let tranche: SellTranche
    let current: Double

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(tranche.index)")
                .font(.caption.weight(.bold))
                .frame(width: 28, height: 28)
                .foregroundStyle(.white)
                .background(color, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("Vender \(Fmt.pct(tranche.share, signed: false))").font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(priceText).font(.subheadline.weight(.bold)).monospacedDigit().foregroundStyle(color)
                }
                Text(detail).font(.caption).foregroundStyle(M3.onSurfaceVariant)
            }
        }
    }

    private var color: Color {
        switch tranche.target {
        case .reached: return SellCall.sell.color
        case .price: return SellCall.sellGradually.color
        case .unreachable: return M3.onSurfaceVariant
        }
    }

    private var priceText: String {
        switch tranche.target {
        case .reached: return "Ya"
        case .price(let p): return Fmt.usd(p)
        case .unreachable: return "—"
        }
    }

    private var detail: String {
        let score = "puntuación de venta \(Int(tranche.score))"
        switch tranche.target {
        case .reached:
            return "Activo: se alcanza la \(score) al precio actual."
        case .price(let p):
            return "Se activa con \(score), a \(Fmt.pct(p / current - 1)) del precio actual."
        case .unreachable:
            return "Con la liquidez actual no se alcanza la \(score) a ningún precio razonable. Llegaría con un dólar al alza o la Fed drenando liquidez."
        }
    }
}

private struct SellComponentBar: View {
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
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(M3.surfaceContainerHigh)
                    Capsule().fill(color).frame(width: geo.size.width * min(1, value / max))
                }
            }
            .frame(height: 8)
        }
    }
}

/// Píldora compacta con el veredicto de venta, para otras pestañas.
struct SellPill: View {
    let decision: SellDecision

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
