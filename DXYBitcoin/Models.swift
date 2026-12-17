import Foundation

/// Cierre de una vela (semanal) de un activo.
struct PricePoint: Codable, Hashable {
    let date: Date
    let close: Double
}

/// Semana con ambos activos alineados.
struct WeekRow: Hashable {
    let date: Date
    let dxy: Double
    let btc: Double
}

/// Régimen del dólar, igual que las bandas del gráfico de referencia.
enum Regime: String {
    case normal
    case dollarUpBTCDown   // banda roja: el dólar sube fuerte y BTC cae
    case dollarUpBTCUp     // banda gris: el dólar sube fuerte y BTC sube
}

/// Estado del dólar desde el punto de vista de la señal.
enum DollarState: String {
    case squeezing          // el DXY aprieta: sube fuerte y no gira
    case firm               // DXY firme, por encima de su media y subiendo
    case neutral            // sin presión clara
    case turning            // DXY gira a la baja sin rally previo
    case turningAfterRally  // DXY gira tras un rally fuerte: el patrón buscado

    var title: String {
        switch self {
        case .squeezing: return "El dólar aprieta"
        case .firm: return "Dólar firme"
        case .neutral: return "Dólar neutral"
        case .turning: return "El dólar gira a la baja"
        case .turningAfterRally: return "Giro del dólar tras rally fuerte"
        }
    }
}

/// Desglose de la puntuación de compra (0 a 100).
struct ScoreComponents: Hashable {
    var dollarTurn: Double   // 0...35
    var drawdown: Double     // 0...30
    var valuation: Double    // 0...20
    var momentum: Double     // 0...15
    var dollarState: DollarState

    var total: Double { dollarTurn + drawdown + valuation + momentum }

    static let maxDollarTurn = 35.0
    static let maxDrawdown = 30.0
    static let maxValuation = 20.0
    static let maxMomentum = 15.0
}

struct AnalysisRow: Identifiable, Hashable {
    var id: Date { date }
    let date: Date
    let dxy: Double
    let btc: Double
    let dxyChange26w: Double?
    let btcChange26w: Double?
    let dxySMA13: Double?
    let dxySMA13Falling: Bool
    let dxyPeak52w: Double?
    let recentDollarRally: Bool
    let btcATH: Double
    let btcDrawdown: Double
    let btcLongSMA: Double?     // media 200 semanas (o la disponible si hay menos historia)
    let regime: Regime
    let components: ScoreComponents?

    var score: Double? { components?.total }
}

struct RegimeSegment: Identifiable, Hashable {
    var id: Date { start }
    let start: Date
    let end: Date
    let regime: Regime
}

struct BuySignal: Identifiable, Hashable {
    var id: Date { date }
    let date: Date
    let btcPrice: Double
    let dxy: Double
    let score: Double
    let return26w: Double?
    let return52w: Double?
    let minPriceNext52w: Double?
}

enum Verdict: String {
    case strongBuy, accumulate, neutral, wait

    /// Mayor es mejor para comprar.
    var rank: Int {
        switch self {
        case .wait: return 0
        case .neutral: return 1
        case .accumulate: return 2
        case .strongBuy: return 3
        }
    }

    init(score: Double, buyThreshold: Double) {
        if score >= buyThreshold + 10 { self = .strongBuy }
        else if score >= buyThreshold { self = .accumulate }
        else if score >= buyThreshold - 25 { self = .neutral }
        else { self = .wait }
    }

    var title: String {
        switch self {
        case .strongBuy: return "Compra fuerte"
        case .accumulate: return "Zona de acumulación"
        case .neutral: return "Neutral: vigilar"
        case .wait: return "Esperar"
        }
    }
}

struct AnalysisResult {
    let rows: [AnalysisRow]
    let segments: [RegimeSegment]
    let signals: [BuySignal]
    let correlation52w: Double?
    let params: EngineParams

    var latest: AnalysisRow? { rows.last(where: { $0.components != nil }) }
}

struct EngineParams: Equatable, Codable {
    /// Subida del DXY en 26 semanas para considerar "dólar sube fuerte".
    var strongDollarThreshold: Double = 0.04
    /// Puntuación a partir de la cual se considera zona de compra.
    var buyThreshold: Double = 60

    private static let key = "engineParams"

    static func stored() -> EngineParams {
        guard let data = UserDefaults.standard.data(forKey: key),
              let p = try? JSONDecoder().decode(EngineParams.self, from: data) else { return EngineParams() }
        return p
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}
