import SwiftUI
import UIKit

/// Paleta y componentes inspirados en Material Design 3: superficies tonales,
/// esquinas generosas, chips y botones rellenos. Se adapta a modo claro y oscuro.
enum M3 {
    private static func dynamic(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }

    static let primary = Color.accentColor
    static let onPrimary = dynamic(0xFFFFFF, 0x2A2478)
    static let primaryContainer = dynamic(0xE4DFFF, 0x413C9E)
    static let onPrimaryContainer = dynamic(0x16105E, 0xE4DFFF)

    static let background = dynamic(0xFBF8FF, 0x131318)
    static let surfaceContainer = dynamic(0xF0ECF7, 0x1F1F26)
    static let surfaceContainerHigh = dynamic(0xE8E5F1, 0x2A2931)
    static let outline = dynamic(0xC8C5D3, 0x47464F)
    static let onSurfaceVariant = dynamic(0x47464F, 0xC8C5D3)

    static let bitcoin = Color(UIColor(hex: 0xF7931A))

    static let corner: CGFloat = 24
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xff) / 255,
                  green: CGFloat((hex >> 8) & 0xff) / 255,
                  blue: CGFloat(hex & 0xff) / 255, alpha: 1)
    }
}

// MARK: - Contenedores

/// Tarjeta tonal (Material "filled card").
struct M3Card<Content: View>: View {
    var title: String? = nil
    var systemImage: String? = nil
    var tint: Color? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title {
                HStack(spacing: 8) {
                    if let systemImage { Image(systemName: systemImage) }
                    Text(title)
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(M3.primary)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(tint ?? M3.surfaceContainer, in: RoundedRectangle(cornerRadius: M3.corner, style: .continuous))
    }
}

/// Pantalla desplazable con fondo Material y separación uniforme entre tarjetas.
struct M3Screen<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(spacing: 12) { content }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
        }
        .background(M3.background.ignoresSafeArea())
    }
}

// MARK: - Controles

struct M3FilledButtonStyle: ButtonStyle {
    var color: Color = M3.primary
    var foreground: Color = M3.onPrimary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .foregroundStyle(foreground)
            .background(color.opacity(configuration.isPressed ? 0.85 : 1), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

struct M3TonalButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .foregroundStyle(M3.onPrimaryContainer)
            .background(M3.primaryContainer.opacity(configuration.isPressed ? 0.8 : 1), in: Capsule())
    }
}

/// Chip de selección (filter chip).
struct M3Chip: View {
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if selected { Image(systemName: "checkmark").font(.caption.weight(.bold)) }
                Text(title)
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .foregroundStyle(selected ? M3.onPrimaryContainer : M3.onSurfaceVariant)
            .background(selected ? M3.primaryContainer : Color.clear, in: Capsule())
            .overlay(Capsule().stroke(selected ? Color.clear : M3.outline, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .animation(.snappy, value: selected)
    }
}

/// Fila etiqueta/valor sin el aspecto de lista de iOS.
struct InfoRow: View {
    let label: String
    let value: String
    var valueColor: Color = .primary

    var body: some View {
        HStack {
            Text(label).foregroundStyle(M3.onSurfaceVariant)
            Spacer()
            Text(value).fontWeight(.medium).foregroundStyle(valueColor).monospacedDigit()
        }
        .font(.subheadline)
    }
}

/// Aviso de conexión o error de descarga.
struct StatusBanner: View {
    @Environment(MarketStore.self) private var store

    var body: some View {
        if !store.isOnline {
            banner("Sin conexión. Se actualizará sola al volver la conexión.", "wifi.slash")
        } else if let msg = store.errorMessage, store.result != nil {
            banner(msg, "exclamationmark.triangle")
        }
    }

    private func banner(_ text: String, _ icon: String) -> some View {
        Label(text, systemImage: icon)
            .font(.footnote)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .foregroundStyle(Color.orange)
            .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
