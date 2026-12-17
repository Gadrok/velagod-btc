import SwiftUI

/// Datos del creador. Cambia aquí el nombre o los enlaces si lo necesitas.
enum AppInfo {
    static let creatorName = "Fernando"
    static let creatorHandle = "Gadrok"
    static let repoURL = URL(string: "https://github.com/Gadrok/velagod-btc")!
    static let profileURL = URL(string: "https://github.com/Gadrok")!

    static var version: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }
}

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            M3Screen {
                VStack(spacing: 12) {
                    Image("AppLogo")
                        .resizable()
                        .frame(width: 96, height: 96)
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .shadow(color: .black.opacity(0.15), radius: 10, y: 5)
                    Text("VelaGod")
                        .font(.system(.title, design: .rounded, weight: .bold))
                    Text("Versión \(AppInfo.version)")
                        .font(.footnote)
                        .foregroundStyle(M3.onSurfaceVariant)
                }
                .padding(.vertical, 16)

                M3Card(title: "Creador", systemImage: "person.crop.circle") {
                    HStack(spacing: 14) {
                        Text(String(AppInfo.creatorName.prefix(1)))
                            .font(.title2.weight(.bold))
                            .foregroundStyle(M3.onPrimaryContainer)
                            .frame(width: 52, height: 52)
                            .background(M3.primaryContainer, in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text(AppInfo.creatorName).font(.headline)
                            Text("@\(AppInfo.creatorHandle) en GitHub")
                                .font(.subheadline)
                                .foregroundStyle(M3.onSurfaceVariant)
                        }
                    }
                    Text("App diseñada y desarrollada por \(AppInfo.creatorName) para seguir la relación entre el dólar, la liquidez y Bitcoin, y detectar buenos momentos de compra y de venta.")
                        .font(.callout)
                    Link(destination: AppInfo.profileURL) {
                        Label("Perfil de GitHub", systemImage: "arrow.up.right.square")
                    }
                    .buttonStyle(M3TonalButtonStyle())
                }

                M3Card(title: "Sobre la app", systemImage: "info.circle") {
                    Text("Reproduce los gráficos DXY vs Bitcoin popularizados por @GustavoBolsa y @MengerMindOpnr y convierte el patrón en señales semanales de compra y de venta, con precios de venta recomendados.")
                        .font(.callout)
                    InfoRow(label: "Datos", value: "Yahoo Finance y FRED (Fed)")
                    InfoRow(label: "Frecuencia", value: "Velas semanales")
                    Link(destination: AppInfo.repoURL) {
                        Label("Código fuente", systemImage: "chevron.left.forwardslash.chevron.right")
                    }
                    .font(.subheadline.weight(.semibold))
                }

                Text("No es asesoramiento financiero. Las decisiones de inversión son responsabilidad de cada usuario.")
                    .font(.caption)
                    .foregroundStyle(M3.onSurfaceVariant)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }
            .navigationTitle("Acerca de")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Cerrar") { dismiss() } }
            }
        }
    }
}
