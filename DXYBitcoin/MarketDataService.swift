import Foundation

enum MarketDataError: LocalizedError {
    case badResponse(String)
    case empty(String)

    var errorDescription: String? {
        switch self {
        case .badResponse(let s): return "Respuesta no válida de Yahoo Finance (\(s))."
        case .empty(let s): return "Sin datos para \(s)."
        }
    }
}

/// Descarga velas semanales del endpoint público de gráficos de Yahoo Finance.
struct YahooFinanceService {
    static let dxySymbol = "DX-Y.NYB"
    static let btcSymbol = "BTC-USD"

    private let hosts = ["query1.finance.yahoo.com", "query2.finance.yahoo.com"]

    func fetchWeekly(symbol: String) async throws -> [PricePoint] {
        var lastError: Error = MarketDataError.empty(symbol)
        for host in hosts {
            do {
                return try await fetch(symbol: symbol, host: host)
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    private func fetch(symbol: String, host: String) async throws -> [PricePoint] {
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        components.path = "/v8/finance/chart/\(symbol)"
        // Con range=max Yahoo ignora el intervalo y devuelve velas mensuales o trimestrales;
        // con un periodo explícito sí respeta las velas semanales.
        components.queryItems = [
            URLQueryItem(name: "period1", value: "0"),
            URLQueryItem(name: "period2", value: String(Int(Date().timeIntervalSince1970))),
            URLQueryItem(name: "interval", value: "1wk"),
            URLQueryItem(name: "includePrePost", value: "false")
        ]
        guard let url = components.url else { throw MarketDataError.badResponse(symbol) }

        // Siempre datos frescos de la red, nunca la caché HTTP del sistema.
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 20)
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw MarketDataError.badResponse("\(symbol), HTTP \(code)")
        }

        let decoded = try JSONDecoder().decode(YahooChartResponse.self, from: data)
        guard let result = decoded.chart.result?.first,
              let timestamps = result.timestamp,
              let closes = result.indicators.quote.first?.close else {
            throw MarketDataError.empty(symbol)
        }
        if let g = result.meta?.dataGranularity, g != "1wk" {
            throw MarketDataError.badResponse("\(symbol): velas de \(g) en vez de semanales")
        }

        var points: [PricePoint] = []
        points.reserveCapacity(timestamps.count)
        for (i, ts) in timestamps.enumerated() where i < closes.count {
            if let c = closes[i], c > 0 {
                points.append(PricePoint(date: Date(timeIntervalSince1970: TimeInterval(ts)), close: c))
            }
        }
        guard !points.isEmpty else { throw MarketDataError.empty(symbol) }
        return points
    }
}

private struct YahooChartResponse: Decodable {
    struct Chart: Decodable {
        let result: [Result]?
    }
    struct Meta: Decodable {
        let dataGranularity: String?
    }
    struct Result: Decodable {
        let meta: Meta?
        let timestamp: [Int]?
        let indicators: Indicators
    }
    struct Indicators: Decodable {
        let quote: [Quote]
    }
    struct Quote: Decodable {
        let close: [Double?]?
    }
    let chart: Chart
}

/// Une las dos series por semana ISO (UTC). Si hay duplicados en una semana se queda el último cierre.
enum SeriesAligner {
    static func align(dxy: [PricePoint], btc: [PricePoint]) -> [WeekRow] {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = TimeZone(identifier: "UTC")!

        func weekStart(_ d: Date) -> Date {
            calendar.dateInterval(of: .weekOfYear, for: d)?.start ?? d
        }
        func bucket(_ s: [PricePoint]) -> [Date: Double] {
            var map: [Date: Double] = [:]
            for p in s.sorted(by: { $0.date < $1.date }) { map[weekStart(p.date)] = p.close }
            return map
        }

        let d = bucket(dxy)
        let b = bucket(btc)
        return Set(d.keys).intersection(b.keys).sorted().map {
            WeekRow(date: $0, dxy: d[$0]!, btc: b[$0]!)
        }
    }
}

/// Caché en disco para que la app funcione sin conexión.
enum MarketCache {
    struct Payload: Codable {
        let dxy: [PricePoint]
        let btc: [PricePoint]
        let fetchedAt: Date
    }

    private static var url: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("market-weekly.json")
    }

    static func load() -> Payload? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Payload.self, from: data)
    }

    static func save(_ payload: Payload) {
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: url, options: .atomic)
        }
    }
}

/// Descarga completa (DXY + BTC), guarda en caché y analiza. Se usa en primer plano y en segundo plano.
enum MarketUpdater {
    static func fetch() async throws -> MarketCache.Payload {
        let service = YahooFinanceService()
        async let d = service.fetchWeekly(symbol: YahooFinanceService.dxySymbol)
        async let b = service.fetchWeekly(symbol: YahooFinanceService.btcSymbol)
        let (dxy, btc) = try await (d, b)
        let payload = MarketCache.Payload(dxy: dxy, btc: btc, fetchedAt: Date())
        MarketCache.save(payload)
        return payload
    }

    static func analyze(_ payload: MarketCache.Payload, params: EngineParams) -> AnalysisResult {
        SignalEngine.analyze(SeriesAligner.align(dxy: payload.dxy, btc: payload.btc), params: params)
    }
}
