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

/// Liquidez neta de la Fed desde FRED (CSV público, sin clave):
/// balance de la Fed (WALCL) − cuenta del Tesoro (WTREGEN) − repos inversos (RRPONTSYD).
/// Es la medida de liquidez en dólares que mejor ha acompañado a BTC desde 2020.
struct FredLiquidityService {
    static let balanceSheet = "WALCL"
    static let treasuryAccount = "WTREGEN"
    static let reverseRepo = "RRPONTSYD"

    func fetchNetLiquidity() async throws -> [PricePoint] {
        async let a = fetch(series: Self.balanceSheet)
        async let t = fetch(series: Self.treasuryAccount)
        async let r = fetch(series: Self.reverseRepo)
        let (walcl, tga, rrp) = try await (a, t, r)
        let liquidity = Self.netLiquidity(walcl: walcl, tga: tga, rrp: rrp)
        guard !liquidity.isEmpty else { throw MarketDataError.empty("liquidez de la Fed") }
        return liquidity
    }

    /// Une las tres series por semana: el balance manda y las otras dos se arrastran desde su último dato.
    static func netLiquidity(walcl: [PricePoint], tga: [PricePoint], rrp: [PricePoint]) -> [PricePoint] {
        let a = SeriesAligner.weekly(toBillions(walcl))
        let t = SeriesAligner.weekly(toBillions(tga))
        let r = SeriesAligner.weekly(toBillions(rrp))
        var ti = 0, ri = 0
        var lastT: Double?, lastR = 0.0
        var out: [PricePoint] = []
        for p in a {
            while ti < t.count && t[ti].date <= p.date { lastT = t[ti].close; ti += 1 }
            while ri < r.count && r[ri].date <= p.date { lastR = r[ri].close; ri += 1 }
            guard let tg = lastT else { continue }
            out.append(PricePoint(date: p.date, close: p.close - tg - lastR))
        }
        return out
    }

    /// FRED publica unas series en millones y otras en miles de millones. Ninguna de las tres
    /// ha superado 20.000 miles de millones, así que un máximo mayor indica que vienen en millones.
    static func toBillions(_ s: [PricePoint]) -> [PricePoint] {
        guard let mx = s.map(\.close).max(), mx > 20_000 else { return s }
        return s.map { PricePoint(date: $0.date, close: $0.close / 1_000) }
    }

    private func fetch(series: String) async throws -> [PricePoint] {
        var components = URLComponents(string: "https://fred.stlouisfed.org/graph/fredgraph.csv")!
        components.queryItems = [
            URLQueryItem(name: "id", value: series),
            URLQueryItem(name: "cosd", value: "2013-01-01")
        ]
        guard let url = components.url else { throw MarketDataError.badResponse(series) }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 20)
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let text = String(data: data, encoding: .utf8) else {
            throw MarketDataError.badResponse("FRED \(series)")
        }
        let points = Self.parseCSV(text)
        guard !points.isEmpty else { throw MarketDataError.empty("FRED \(series)") }
        return points
    }

    /// CSV "fecha,valor" con cabecera; los huecos vienen como "." o vacíos.
    static func parseCSV(_ text: String) -> [PricePoint] {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd"
        var out: [PricePoint] = []
        for line in text.split(whereSeparator: \.isNewline).dropFirst() {
            let parts = line.split(separator: ",", omittingEmptySubsequences: false)
            guard parts.count >= 2,
                  let date = formatter.date(from: parts[0].trimmingCharacters(in: .whitespaces)),
                  let value = Double(parts[1].trimmingCharacters(in: .whitespaces)) else { continue }
            out.append(PricePoint(date: date, close: value))
        }
        return out
    }
}

/// Une las series por semana ISO (UTC). Si hay duplicados en una semana se queda el último dato.
enum SeriesAligner {
    private static let calendar: Calendar = {
        var c = Calendar(identifier: .iso8601)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    static func weekStart(_ d: Date) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: d)?.start ?? d
    }

    private static func bucket(_ s: [PricePoint]) -> [Date: Double] {
        var map: [Date: Double] = [:]
        for p in s.sorted(by: { $0.date < $1.date }) { map[weekStart(p.date)] = p.close }
        return map
    }

    /// Una serie con un dato por semana (el último), ordenada.
    static func weekly(_ s: [PricePoint]) -> [PricePoint] {
        bucket(s).map { PricePoint(date: $0.key, close: $0.value) }.sorted { $0.date < $1.date }
    }

    /// La liquidez se arrastra desde su último dato, como mucho 3 semanas (la Fed publica con unos días de retraso).
    static func align(dxy: [PricePoint], btc: [PricePoint], liquidity: [PricePoint]? = nil) -> [WeekRow] {
        let d = bucket(dxy)
        let b = bucket(btc)
        let liq = weekly(liquidity ?? [])
        let maxLag: TimeInterval = 3 * 7 * 86_400
        var li = 0
        var last: PricePoint?
        return Set(d.keys).intersection(b.keys).sorted().map { week in
            while li < liq.count && liq[li].date <= week { last = liq[li]; li += 1 }
            let value = last.flatMap { week.timeIntervalSince($0.date) <= maxLag ? $0.close : nil }
            return WeekRow(date: week, dxy: d[week]!, btc: b[week]!, liquidity: value)
        }
    }
}

/// Caché en disco para que la app funcione sin conexión.
enum MarketCache {
    struct Payload: Codable {
        let dxy: [PricePoint]
        let btc: [PricePoint]
        /// Liquidez neta de la Fed (semanal, miles de millones de USD). Opcional: si FRED falla, la app sigue.
        var liquidity: [PricePoint]? = nil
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

/// Descarga completa (DXY + BTC + liquidez), guarda en caché y analiza. Se usa en primer plano y en segundo plano.
enum MarketUpdater {
    static func fetch() async throws -> MarketCache.Payload {
        let service = YahooFinanceService()
        async let d = service.fetchWeekly(symbol: YahooFinanceService.dxySymbol)
        async let b = service.fetchWeekly(symbol: YahooFinanceService.btcSymbol)
        async let l = fetchLiquidity()
        let (dxy, btc) = try await (d, b)
        // La liquidez no es imprescindible: si FRED falla se reutiliza la guardada.
        let freshLiquidity = await l
        let liquidity = freshLiquidity ?? MarketCache.load()?.liquidity
        let payload = MarketCache.Payload(dxy: dxy, btc: btc, liquidity: liquidity, fetchedAt: Date())
        MarketCache.save(payload)
        return payload
    }

    private static func fetchLiquidity() async -> [PricePoint]? {
        try? await FredLiquidityService().fetchNetLiquidity()
    }

    static func analyze(_ payload: MarketCache.Payload, params: EngineParams) -> AnalysisResult {
        SignalEngine.analyze(SeriesAligner.align(dxy: payload.dxy, btc: payload.btc, liquidity: payload.liquidity),
                             params: params)
    }
}
