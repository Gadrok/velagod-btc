import Foundation
import Network
import Observation

@MainActor
@Observable
final class MarketStore {
    private(set) var result: AnalysisResult?
    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private(set) var lastUpdated: Date?
    private(set) var isOnline = true
    private(set) var params: EngineParams

    /// Antigüedad máxima de los datos antes de volver a descargar al abrir la app.
    static let maxAge: TimeInterval = 10 * 60

    @ObservationIgnored private var payload: MarketCache.Payload?
    @ObservationIgnored private let monitor = NWPathMonitor()
    @ObservationIgnored private var lastLoadFailed = false

    init() {
        params = EngineParams.stored()
        if let cached = MarketCache.load() {
            apply(cached)
        }
        startNetworkMonitor()
    }

    var isStale: Bool {
        guard let d = lastUpdated else { return true }
        return Date().timeIntervalSince(d) > Self.maxAge
    }

    /// Descarga siempre de Internet.
    func load() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let fresh = try await MarketUpdater.fetch()
            apply(fresh)
            lastLoadFailed = false
            if let result { await SignalNotifier.evaluate(result) }
        } catch {
            lastLoadFailed = true
            errorMessage = result == nil
                ? "No se pudieron descargar los datos: \(error.localizedDescription)"
                : "No se pudo actualizar desde Internet. Se muestran los datos guardados."
        }
    }

    /// Descarga solo si los datos tienen más de `maxAge`.
    func refreshIfStale() async {
        if isStale { await load() }
    }

    func updateParams(_ new: EngineParams) {
        guard new != params else { return }
        params = new
        params.save()
        recompute()
    }

    func resetParams() { updateParams(EngineParams()) }

    private func apply(_ p: MarketCache.Payload) {
        payload = p
        lastUpdated = p.fetchedAt
        recompute()
    }

    private func recompute() {
        guard let payload else { return }
        result = MarketUpdater.analyze(payload, params: params)
    }

    // MARK: - Conectividad

    private func startNetworkMonitor() {
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            Task { @MainActor in self?.connectivityChanged(online) }
        }
        monitor.start(queue: DispatchQueue(label: "dxybitcoin.network"))
    }

    private func connectivityChanged(_ online: Bool) {
        let recovered = online && !isOnline
        isOnline = online
        // Al recuperar la conexión, reintenta si la última descarga falló o los datos son viejos.
        if recovered && (lastLoadFailed || isStale) {
            Task { await load() }
        }
    }
}
