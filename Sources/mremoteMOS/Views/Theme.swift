import SwiftUI
import AppKit
import MremoteMOSCore

/// Sistema visual de mremoteMOS.
/// Regla: neutros del sistema (se adaptan a claro/oscuro) + UN solo acento ("petróleo").
/// El rojo se reserva exclusivamente para errores; todo lo demás es neutro o acento.
enum Theme {
    /// Acento para indicadores, iconos activos y texto destacado.  Claro #2E7D8C · Oscuro #62B6C5
    static let accentNS = NSColor(name: "mosAccent") { a in
        a.bestMatch(from: [.darkAqua, .vibrantDark]) != nil
            ? NSColor(srgbRed: 0.384, green: 0.714, blue: 0.773, alpha: 1)
            : NSColor(srgbRed: 0.180, green: 0.490, blue: 0.549, alpha: 1)
    }
    /// Relleno de selección (siempre con texto blanco legible).  Claro #2E7D8C · Oscuro #2B6E7A
    static let selectionNS = NSColor(name: "mosSelection") { a in
        a.bestMatch(from: [.darkAqua, .vibrantDark]) != nil
            ? NSColor(srgbRed: 0.169, green: 0.431, blue: 0.478, alpha: 1)
            : NSColor(srgbRed: 0.180, green: 0.490, blue: 0.549, alpha: 1)
    }
    static let accent = Color(nsColor: accentNS)
    static let selection = Color(nsColor: selectionNS)
    static let danger = Color(nsColor: .systemRed)

    /// Superficie sutil para elementos elevados (pestaña activa, cabeceras).
    static let raised = Color(nsColor: .controlBackgroundColor)
    static let hairline = Color(nsColor: .separatorColor)
}

/// Indicador único de estado de sesión: forma (anillo / punto) + acento; rojo solo si falló.
struct StatusDot: View {
    let state: SessionState
    var size: CGFloat = 7

    var body: some View {
        ZStack {
            switch state {
            case .connected:
                Circle().fill(Theme.accent)
            case .connecting:
                Circle().strokeBorder(Theme.accent, lineWidth: 1.5)
            case .failed:
                Circle().fill(Theme.danger)
            default:
                Circle().strokeBorder(Color.secondary.opacity(0.6), lineWidth: 1.2)
            }
        }
        .frame(width: size, height: size)
        .help(state.label)
        .accessibilityLabel(state.label)
    }
}

/// Fondo translúcido nativo (barra lateral / inspector).
struct VisualEffect: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .sidebar
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = material
        v.blendingMode = .behindWindow
        v.state = .followsWindowActiveState
        return v
    }
    func updateNSView(_ v: NSVisualEffectView, context: Context) { v.material = material }
}

/// Cabecera discreta de sección (sentence case, sin mayúsculas forzadas).
struct PaneHeader<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 6) {
            Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
            Spacer(minLength: 4)
            trailing()
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 12)
        .frame(height: 30)
    }
}

extension PaneHeader where Trailing == EmptyView {
    init(title: String) { self.init(title: title) { EmptyView() } }
}
