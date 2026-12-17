import SwiftUI

/// Respuesta directa a "¿compro o espero?", derivada de la puntuación del modelo.
enum BuyCall: String {
    case buy, buyGradually, waitClose, wait

    init(score: Double, buyThreshold: Double) {
        if score >= buyThreshold + 10 { self = .buy }
        else if score >= buyThreshold { self = .buyGradually }
        else if score >= buyThreshold - 10 { self = .waitClose }
        else { self = .wait }
    }

    /// Mayor es mejor para comprar.
    var rank: Int {
        switch self {
        case .wait: return 0
        case .waitClose: return 1
        case .buyGradually: return 2
        case .buy: return 3
        }
    }

    var isBuy: Bool { rank >= BuyCall.buyGradually.rank }

    var headline: String {
        switch self {
        case .buy: return "Compra"
        case .buyGradually: return "Compra poco a poco"
        case .waitClose: return "Espera, se acerca"
        case .wait: return "Espera"
        }
    }

    var oneLiner: String {
        switch self {
        case .buy:
            return "Se dan las condiciones de los grandes suelos de BTC. Buen momento para comprar, repartido en varias compras."
        case .buyGradually:
            return "Zona de compra. Compra en pequeñas cantidades y periódicamente, sin meter todo de golpe."
        case .waitClose:
            return "Todavía no es momento, pero falta poco. Prepárate y vigila los avisos."
        case .wait:
            return "No es momento de comprar según el modelo. Mejor esperar."
        }
    }

    var icon: String {
        switch self {
        case .buy: return "checkmark.seal.fill"
        case .buyGradually: return "cart.fill.badge.plus"
        case .waitClose: return "hourglass"
        case .wait: return "hand.raised.fill"
        }
    }

    var color: Color {
        switch self {
        case .buy: return Color(UIColor(hex: 0x1E8E3E))
        case .buyGradually: return Color(UIColor(hex: 0x00897B))
        case .waitClose: return Color(UIColor(hex: 0xE37400))
        case .wait: return Color(UIColor(hex: 0xD93025))
        }
    }
}

/// Estado de cada pilar de la decisión.
enum PillarStatus {
    case good, partial, bad

    var icon: String {
        switch self {
        case .good: return "checkmark.circle.fill"
        case .partial: return "circle.lefthalf.filled"
        case .bad: return "xmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .good: return BuyCall.buy.color
        case .partial: return BuyCall.waitClose.color
        case .bad: return BuyCall.wait.color
        }
    }
}

struct Pillar: Identifiable {
    var id: String { title }
    let title: String
    let detail: String
    let status: PillarStatus
}

/// Todo lo que la pestaña "¿Compro?" y los avisos necesitan saber.
struct Decision {
    let call: BuyCall
    let score: Double
    let threshold: Double
    let pillars: [Pillar]
    let nextStep: String
    let date: Date

    init?(result: AnalysisResult) {
        guard let row = result.latest, let comps = row.components else { return nil }
        score = comps.total
        threshold = result.params.buyThreshold
        call = BuyCall(score: score, buyThreshold: threshold)
        date = row.date
        pillars = Decision.pillars(row: row, comps: comps)
        nextStep = Decision.nextStep(call: call, score: score, threshold: threshold, row: row, comps: comps)
    }

    var pointsToBuy: Double { max(0, threshold - score) }

    // MARK: - Pilares en lenguaje claro

    private static func pillars(row: AnalysisRow, comps: ScoreComponents) -> [Pillar] {
        var out: [Pillar] = []

        let dollar: (String, PillarStatus) = {
            switch comps.dollarState {
            case .turningAfterRally:
                return ("Ya ha girado a la baja tras una subida fuerte. Es la señal que históricamente ha marcado los suelos de BTC.", .good)
            case .turning:
                return ("Baja, pero sin una subida fuerte previa. Ayuda, aunque es una señal más débil.", .partial)
            case .neutral:
                return ("Sin dirección clara. Ni ayuda ni perjudica.", .partial)
            case .firm:
                return ("Está firme y por encima de su media. Mientras siga así, BTC suele tener el viento en contra.", .bad)
            case .squeezing:
                return ("Sigue subiendo con fuerza. En ciclos anteriores BTC siguió cayendo mientras duró.", .bad)
            }
        }()
        out.append(Pillar(title: "El dólar (DXY)", detail: dollar.0, status: dollar.1))

        let dd = row.btcDrawdown
        let ddText = "BTC está un \(Fmt.pct(dd, signed: false)) por debajo de su máximo (\(Fmt.usd(row.btcATH)))."
        if dd >= 0.5 {
            out.append(Pillar(title: "Precio de BTC", detail: ddText + " Rebajas de suelo de ciclo.", status: .good))
        } else if dd >= 0.3 {
            out.append(Pillar(title: "Precio de BTC", detail: ddText + " Corrección seria, pero los suelos suelen llegar más abajo.", status: .partial))
        } else {
            out.append(Pillar(title: "Precio de BTC", detail: ddText + " Está cerca de máximos: comprar ahora es caro.", status: .bad))
        }

        if let long = row.btcLongSMA {
            let ratio = row.btc / long
            let text = "Cotiza a \(Fmt.num(ratio))x su media de 200 semanas (\(Fmt.usd(long)))."
            let status: PillarStatus = ratio <= 1.2 ? .good : (ratio <= 2 ? .partial : .bad)
            let tail: String
            switch status {
            case .good: tail = " Precio históricamente barato."
            case .partial: tail = " Precio razonable, no de saldo."
            case .bad: tail = " Muy por encima de su valor de largo plazo."
            }
            out.append(Pillar(title: "Valoración", detail: text + tail, status: status))
        }
        return out
    }

    private static func nextStep(call: BuyCall, score: Double, threshold: Double,
                                 row: AnalysisRow, comps: ScoreComponents) -> String {
        let level = row.dxySMA13.map { Fmt.num($0) } ?? "su media de 13 semanas"
        switch call {
        case .buy:
            return "Reparte la compra en 3 o 4 semanas. Dejará de ser momento si la puntuación baja de \(Int(threshold)); te avisaremos."
        case .buyGradually:
            return "Compras pequeñas y regulares (por ejemplo, semanales). Si el dólar sigue cayendo y la puntuación pasa de \(Int(threshold + 10)), será momento de comprar con más decisión."
        case .waitClose, .wait:
            let missing = Int((threshold - score).rounded(.up))
            var s = "Faltan \(missing) puntos para la zona de compra (\(Int(threshold)))."
            switch comps.dollarState {
            case .squeezing, .firm, .neutral:
                s += " Lo que más acercaría la compra: que el DXY cierre una semana por debajo de \(level) y su media empiece a bajar."
            case .turning, .turningAfterRally:
                s += " El dólar ya acompaña; falta que BTC se abarate más."
            }
            return s
        }
    }
}
