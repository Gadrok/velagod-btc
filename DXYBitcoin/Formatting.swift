import SwiftUI

enum Fmt {
    static func usd(_ v: Double) -> String {
        v.formatted(.currency(code: "USD").precision(.fractionLength(0)))
    }
    static func num(_ v: Double, _ decimals: Int = 2) -> String {
        v.formatted(.number.precision(.fractionLength(decimals)))
    }
    static func pct(_ v: Double?, signed: Bool = true) -> String {
        guard let v else { return "–" }
        let s = v.formatted(.percent.precision(.fractionLength(1)))
        return signed && v > 0 ? "+" + s : s
    }
    static func date(_ d: Date) -> String {
        d.formatted(.dateTime.day().month(.abbreviated).year())
    }
    /// Miles de millones de USD expresados en billones (10^12), p. ej. "6,15 bill. $".
    static func trillions(_ billions: Double) -> String {
        "\(num(billions / 1_000)) bill. $"
    }
    static func shortBTC(_ v: Double) -> String {
        if v >= 1000 { return "\(Int(v / 1000))k" }
        if v >= 1 { return "\(Int(v))" }
        return Fmt.num(v, 2)
    }
}

extension Verdict {
    var color: Color {
        switch self {
        case .strongBuy: return BuyCall.buy.color
        case .accumulate: return BuyCall.buyGradually.color
        case .neutral: return BuyCall.waitClose.color
        case .wait: return BuyCall.wait.color
        }
    }
}

extension Regime {
    var color: Color {
        switch self {
        case .normal: return .clear
        case .dollarUpBTCDown: return .red.opacity(0.16)
        case .dollarUpBTCUp: return .gray.opacity(0.22)
        }
    }
}

enum Palette {
    static let dxy = M3.primary
    static let btc = M3.bitcoin
    static let buy = BuyCall.buy.color
    static let sell = SellCall.sell.color
    static let liquidity = Color(UIColor(hex: 0x00897B))
}

extension PillarStatus {
    /// En "¿Vendo?" un pilar "bueno" es el que empuja a vender: se pinta como alerta.
    var sellIcon: String {
        switch self {
        case .good: return "flame.fill"
        case .partial: return "circle.lefthalf.filled"
        case .bad: return "minus.circle.fill"
        }
    }

    var sellColor: Color {
        switch self {
        case .good: return SellCall.sell.color
        case .partial: return SellCall.sellGradually.color
        case .bad: return SellCall.hold.color
        }
    }
}
