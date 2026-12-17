import SwiftUI

enum Onboarding {
    static let acceptedKey = "onboardingAccepted"
}

/// Bienvenida que aparece la primera vez que se abre la app.
struct OnboardingView: View {
    let onAccept: () -> Void

    @State private var page = 0
    @State private var understood = false
    @State private var notificationsAnswered = false

    private let lastPage = 3

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                welcome.tag(0)
                howItWorks.tag(1)
                notifications.tag(2)
                disclaimer.tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.snappy, value: page)

            HStack(spacing: 8) {
                ForEach(0...lastPage, id: \.self) { i in
                    Capsule()
                        .fill(i == page ? M3.primary : M3.outline)
                        .frame(width: i == page ? 22 : 8, height: 8)
                }
            }
            .animation(.snappy, value: page)
            .padding(.bottom, 16)

            Group {
                if page < lastPage {
                    Button("Siguiente") { page += 1 }
                        .buttonStyle(M3FilledButtonStyle())
                } else {
                    Button("Aceptar y empezar", action: onAccept)
                        .buttonStyle(M3FilledButtonStyle())
                        .disabled(!understood)
                        .opacity(understood ? 1 : 0.4)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .background(M3.background.ignoresSafeArea())
        .interactiveDismissDisabled()
    }

    // MARK: - Páginas

    private var welcome: some View {
        OnboardingPage {
            Image("AppLogo")
                .resizable()
                .frame(width: 120, height: 120)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .shadow(color: .black.opacity(0.15), radius: 12, y: 6)
        } title: {
            "Bienvenido a VelaGod"
        } text: {
            "Te dice, al grano, si es buen momento para comprar Bitcoin, para vender o para esperar, según el dólar y la liquidez."
        }
    }

    private var howItWorks: some View {
        OnboardingPage {
            symbol("dollarsign.arrow.circlepath")
        } title: {
            "Cómo funciona"
        } text: {
            "Bitcoin sube cuando sobra liquidez y sufre cuando se retira. Los suelos han llegado cuando el dólar (DXY) termina una subida fuerte y gira a la baja; los techos, con BTC caro y eufórico mientras el dólar se endurece y la Fed drena liquidez. La app puntúa de 0 a 100 la compra y la venta y te da precios de venta."
        } extra: {
            VStack(alignment: .leading, spacing: 10) {
                feature("checkmark.seal", "¿Compro?", "La respuesta directa: comprar o esperar.")
                feature("chart.line.downtrend.xyaxis", "¿Vendo?", "Cuándo y a qué precio recoger beneficios.")
                feature("scope", "Señal", "La puntuación y los gatillos en detalle.")
                feature("chart.xyaxis.line", "Gráficos", "DXY frente a BTC con las zonas de compra.")
                feature("clock.arrow.circlepath", "Histórico", "Cómo funcionaron las señales pasadas.")
            }
            .padding(16)
            .background(M3.surfaceContainer, in: RoundedRectangle(cornerRadius: M3.corner, style: .continuous))
        }
    }

    private var notifications: some View {
        OnboardingPage {
            symbol("bell.badge")
        } title: {
            "Avisos"
        } text: {
            "La app comprueba los datos en segundo plano y te avisa cuando pasa a zona de compra o de venta, cuando el dólar confirma el giro o cuando deja de ser momento de comprar o vender."
        } extra: {
            if notificationsAnswered {
                Label("Preferencia guardada. Puedes cambiarla en Ajustes.", systemImage: "checkmark.circle.fill")
                    .font(.subheadline)
                    .foregroundStyle(BuyCall.buy.color)
            } else {
                VStack(spacing: 10) {
                    Button {
                        Task {
                            _ = await SignalNotifier.requestPermission()
                            notificationsAnswered = true
                            page = lastPage
                        }
                    } label: {
                        Label("Activar avisos", systemImage: "bell")
                    }
                    .buttonStyle(M3TonalButtonStyle())
                    Button("Ahora no") { notificationsAnswered = true; page = lastPage }
                        .font(.subheadline)
                }
            }
        }
    }

    private var disclaimer: some View {
        OnboardingPage {
            symbol("exclamationmark.shield")
        } title: {
            "Antes de empezar"
        } text: {
            "VelaGod es una herramienta de análisis personal. Se basa en una relación histórica con pocos ciclos que puede dejar de cumplirse. No es asesoramiento financiero: las decisiones de inversión son tuyas."
        } extra: {
            Toggle(isOn: $understood) {
                Text("He leído y entiendo que no es asesoramiento financiero")
                    .font(.subheadline)
            }
            .toggleStyle(CheckboxToggleStyle())
            .padding(16)
            .background(M3.surfaceContainer, in: RoundedRectangle(cornerRadius: M3.corner, style: .continuous))
        }
    }

    // MARK: - Piezas

    private func symbol(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 48, weight: .semibold))
            .foregroundStyle(M3.onPrimaryContainer)
            .frame(width: 120, height: 120)
            .background(M3.primaryContainer, in: RoundedRectangle(cornerRadius: 36, style: .continuous))
    }

    private func feature(_ icon: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).foregroundStyle(M3.primary).frame(width: 24)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(text).font(.footnote).foregroundStyle(M3.onSurfaceVariant)
            }
        }
    }
}

private struct OnboardingPage<Header: View, Extra: View>: View {
    @ViewBuilder var header: Header
    var title: () -> String
    var text: () -> String
    @ViewBuilder var extra: Extra

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                header.padding(.top, 48)
                Text(title())
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .multilineTextAlignment(.center)
                Text(text())
                    .font(.body)
                    .foregroundStyle(M3.onSurfaceVariant)
                    .multilineTextAlignment(.center)
                extra
            }
            .padding(.horizontal, 28)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

extension OnboardingPage where Extra == EmptyView {
    init(@ViewBuilder header: () -> Header, title: @escaping () -> String, text: @escaping () -> String) {
        self.header = header()
        self.title = title
        self.text = text
        self.extra = EmptyView()
    }
}

struct CheckboxToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: configuration.isOn ? "checkmark.square.fill" : "square")
                    .font(.title3)
                    .foregroundStyle(configuration.isOn ? M3.primary : M3.onSurfaceVariant)
                configuration.label
                    .foregroundStyle(Color.primary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
        }
        .buttonStyle(.plain)
    }
}
