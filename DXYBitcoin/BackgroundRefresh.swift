import BackgroundTasks
import Foundation
import UserNotifications

/// Actualización en segundo plano (Background App Refresh). iOS decide el momento exacto;
/// se pide como mínimo cada 2 horas.
enum BackgroundRefresh {
    static let taskID = "dxybitcoin.refresh"

    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: taskID)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 2 * 60 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    static func run() async {
        guard let payload = try? await MarketUpdater.fetch() else { return }
        let result = MarketUpdater.analyze(payload, params: EngineParams.stored())
        SignalNotifier.evaluate(result)
    }
}

/// Notificaciones locales cuando mejora el veredicto o el dólar confirma el giro.
enum SignalNotifier {
    private static let verdictKey = "lastVerdict"
    private static let stateKey = "lastDollarState"

    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    static func evaluate(_ result: AnalysisResult) {
        guard let row = result.latest, let comps = row.components else { return }
        let verdict = Verdict(score: comps.total, buyThreshold: result.params.buyThreshold)
        let defaults = UserDefaults.standard
        let previousVerdict = defaults.string(forKey: verdictKey).flatMap(Verdict.init(rawValue:))
        let previousState = defaults.string(forKey: stateKey).flatMap(DollarState.init(rawValue:))
        defaults.set(verdict.rawValue, forKey: verdictKey)
        defaults.set(comps.dollarState.rawValue, forKey: stateKey)

        // Primera ejecución: solo se guarda el estado.
        guard let previousVerdict, let previousState else { return }

        let score = Int(comps.total.rounded())
        if verdict.rank > previousVerdict.rank && verdict.rank >= Verdict.accumulate.rank {
            notify(title: "BTC: \(verdict.title)",
                   body: "Puntuación \(score)/100. BTC \(Fmt.usd(row.btc)), DXY \(Fmt.num(row.dxy)). \(comps.dollarState.title).")
        } else if comps.dollarState == .turningAfterRally && previousState != .turningAfterRally {
            notify(title: "El dólar gira tras su rally",
                   body: "DXY \(Fmt.num(row.dxy)) bajo su media de 13 semanas. Puntuación BTC \(score)/100: vigila la zona de compra.")
        } else if verdict.rank < previousVerdict.rank && previousVerdict.rank >= Verdict.accumulate.rank {
            notify(title: "BTC sale de la zona de compra",
                   body: "Puntuación \(score)/100 (\(verdict.title)).")
        }
    }

    private static func notify(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}
