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
        await SignalNotifier.evaluate(result)
    }
}

/// Sin delegado, iOS descarta los avisos que llegan con la app abierta. Como la app comprueba
/// los datos cada 15 minutos en primer plano, un cambio de veredicto se perdía y además
/// quedaba guardado como "ya avisado", así que tampoco llegaba después en segundo plano.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}

/// Avisos locales. Usan el mismo veredicto que la pestaña "¿Compro?".
enum SignalNotifier {
    enum Event: String, CaseIterable {
        case enteredBuyZone, upgradedToBuy, approaching, dollarTurned, leftBuyZone
        case enteredSellZone, upgradedToSell, approachingSell, leftSellZone
    }

    private static let callKey = "notifier.lastCall"
    private static let sellCallKey = "notifier.lastSellCall"
    private static let stateKey = "notifier.lastDollarState"
    private static let sentKey = "notifier.sentDates"
    private static let lastSentKey = "notifier.lastSent"

    /// Un mismo tipo de aviso no se repite en este plazo. La vela semanal está en curso y la
    /// puntuación puede oscilar alrededor del umbral varias veces en una semana.
    static let cooldown: TimeInterval = 3 * 86_400

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// Último aviso enviado (título y fecha), para mostrarlo en Ajustes.
    static var lastSent: (title: String, date: Date)? {
        guard let d = UserDefaults.standard.dictionary(forKey: lastSentKey),
              let t = d["title"] as? String, let ts = d["date"] as? Double else { return nil }
        return (t, Date(timeIntervalSince1970: ts))
    }

    /// Compara con el último estado guardado y envía los avisos de compra y de venta que procedan.
    @discardableResult
    static func evaluate(_ result: AnalysisResult) async -> Event? {
        let buy = await evaluateBuy(result)
        let sell = await evaluateSell(result)
        return buy ?? sell
    }

    private static func evaluateSell(_ result: AnalysisResult) async -> Event? {
        guard let decision = SellDecision(result: result), let row = result.latest else { return nil }
        let defaults = UserDefaults.standard
        let previous = defaults.string(forKey: sellCallKey).flatMap(SellCall.init(rawValue:))
        defaults.set(decision.call.rawValue, forKey: sellCallKey)

        guard let previous, let event = sellEvent(from: previous, to: decision.call) else { return nil }
        guard !recentlySent(event) else { return nil }

        let score = Int(decision.score.rounded())
        let market = "BTC \(Fmt.usd(row.btc)), DXY \(Fmt.num(row.dxy))."
        let target = decision.recommendedPrice.map { " Siguiente precio de venta: \(Fmt.usd($0))." } ?? ""
        let title: String
        let body: String
        switch event {
        case .enteredSellZone, .upgradedToSell:
            title = "Momento de vender: \(decision.call.headline.lowercased())"
            body = "\(decision.call.oneLiner) Puntuación de venta \(score)/100.\(target) \(market)"
        case .approachingSell:
            title = "BTC se acerca a la zona de venta"
            body = "Puntuación de venta \(score)/100; la venta empieza en \(Int(decision.threshold)).\(target) \(market)"
        default:
            title = "Ya no es momento de vender"
            body = "Veredicto: \(decision.call.headline) (\(score)/100). \(market)"
        }
        let status = await authorizationStatus()
        guard status == .authorized || status == .provisional else { return nil }
        markSent(event, title: title)
        await notify(title: title, body: body)
        return event
    }

    /// Qué aviso de venta corresponde a un cambio de veredicto (pura).
    static func sellEvent(from previous: SellCall, to current: SellCall) -> Event? {
        if current.isSell && !previous.isSell { return .enteredSellZone }
        if current == .sell && previous == .sellGradually { return .upgradedToSell }
        if !current.isSell && previous.isSell { return .leftSellZone }
        if current == .watch && previous == .hold { return .approachingSell }
        return nil
    }

    private static func evaluateBuy(_ result: AnalysisResult) async -> Event? {
        guard let decision = Decision(result: result),
              let row = result.latest, let comps = row.components else { return nil }
        let defaults = UserDefaults.standard
        let previousCall = defaults.string(forKey: callKey).flatMap(BuyCall.init(rawValue:))
        let previousState = defaults.string(forKey: stateKey).flatMap(DollarState.init(rawValue:))
        defaults.set(decision.call.rawValue, forKey: callKey)
        defaults.set(comps.dollarState.rawValue, forKey: stateKey)

        // Primera ejecución: solo se guarda el estado.
        guard let previousCall, let previousState else { return nil }
        guard let event = event(from: previousCall, to: decision.call,
                                previousState: previousState, state: comps.dollarState) else { return nil }
        guard !recentlySent(event) else { return nil }

        let score = Int(decision.score.rounded())
        let market = "BTC \(Fmt.usd(row.btc)), DXY \(Fmt.num(row.dxy))."
        let title: String
        let body: String
        switch event {
        case .enteredBuyZone, .upgradedToBuy:
            title = "Momento de comprar: \(decision.call.headline.lowercased())"
            body = "\(decision.call.oneLiner) Puntuación \(score)/100. \(market)"
        case .approaching:
            title = "BTC se acerca a la zona de compra"
            body = "Puntuación \(score)/100; la compra empieza en \(Int(decision.threshold)). \(market)"
        case .dollarTurned:
            title = "El dólar gira tras su rally"
            body = "Es la señal que suele preceder a los suelos de BTC. Veredicto: \(decision.call.headline) (\(score)/100). \(market)"
        case .leftBuyZone, .enteredSellZone, .upgradedToSell, .approachingSell, .leftSellZone:
            title = "Ya no es momento de comprar"
            body = "Veredicto: \(decision.call.headline) (\(score)/100). \(market)"
        }
        let status = await authorizationStatus()
        guard status == .authorized || status == .provisional else { return nil }
        markSent(event, title: title)
        await notify(title: title, body: body)
        return event
    }

    /// Qué aviso corresponde a un cambio de estado (pura: se puede probar sin notificaciones).
    static func event(from previous: BuyCall, to current: BuyCall,
                      previousState: DollarState, state: DollarState) -> Event? {
        if current.isBuy && !previous.isBuy { return .enteredBuyZone }
        if current == .buy && previous == .buyGradually { return .upgradedToBuy }
        if !current.isBuy && previous.isBuy { return .leftBuyZone }
        if state == .turningAfterRally && previousState != .turningAfterRally { return .dollarTurned }
        if current == .waitClose && previous == .wait { return .approaching }
        return nil
    }

    /// Aviso de prueba, con unos segundos de retraso para poder salir de la app y verlo.
    static func sendTest() async {
        await notify(title: "Aviso de prueba de VelaGod",
                     body: "Los avisos funcionan. Te escribiremos cuando cambie el veredicto de compra o de venta.",
                     delay: 5)
    }

    // MARK: - Privado

    private static func recentlySent(_ event: Event) -> Bool {
        let sent = UserDefaults.standard.dictionary(forKey: sentKey) as? [String: Double] ?? [:]
        guard let ts = sent[event.rawValue] else { return false }
        return Date().timeIntervalSince1970 - ts < cooldown
    }

    private static func markSent(_ event: Event, title: String) {
        let defaults = UserDefaults.standard
        let now = Date().timeIntervalSince1970
        var sent = defaults.dictionary(forKey: sentKey) as? [String: Double] ?? [:]
        sent[event.rawValue] = now
        defaults.set(sent, forKey: sentKey)
        defaults.set(["title": title, "date": now], forKey: lastSentKey)
    }

    private static func notify(title: String, body: String, delay: TimeInterval? = nil) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = delay.map { UNTimeIntervalNotificationTrigger(timeInterval: $0, repeats: false) }
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)
        try? await UNUserNotificationCenter.current().add(request)
    }
}
