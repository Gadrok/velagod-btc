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
    static func shortBTC(_ v: Double) -> String {
        if v >= 1000 { return "\(Int(v / 1000))k" }
        if v >= 1 { return "\(Int(v))" }
        return Fmt.num(v, 2)
    }
}

extension Verdict {
    var color: Color {
        switch self {
        case .strongBuy: return .green
        case .accumulate: return .mint
        case .neutral: return .orange
        case .wait: return .red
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
    static let dxy = Color.orange
    static let btc = Color.blue
    static let buy = Color.green
}
