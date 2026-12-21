import Foundation
import AppKit
import SwiftUI
import MremoteMOSCore

/// Base de todas las sesiones abiertas en pestañas (equivalente a `InterfaceControl` + `ProtocolBase`).
class SessionController: NSObject, ObservableObject, SessionProtocol, Identifiable {
    let id = UUID()
    let node: ConnectionNode
    let options: ConnectOptions
    @Published var state: SessionState = .idle {
        didSet { if oldValue != state { onStateChange?(state); store?.sessionStateChanged(self) } }
    }
    @Published var title: String
    var onStateChange: ((SessionState) -> Void)?
    weak var store: AppStore?
    var panel: String

    private var _view: NSView?
    var view: NSView {
        if let v = _view { return v }
        let v = makeView(); _view = v; return v
    }

    init(node: ConnectionNode, options: ConnectOptions, store: AppStore) {
        self.node = node
        self.options = options
        self.store = store
        self.title = node.name.isEmpty ? node.hostname : node.name
        self.panel = options.panel ?? node.panel
        super.init()
    }

    func makeView() -> NSView { NSView() }
    func connect() {}
    func disconnect() {}
    func reconnect() { disconnect(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.connect() } }
    func send(text: String) {}
    func focus() {}
    /// Limpieza al cerrar la pestaña.
    func close() { disconnect() }

    var username: String { options.noCredentials ? "" : node.username }
    var password: String { options.noCredentials ? "" : node.password }
    var secrets: [String] { [node.password, node.value("RDGatewayPassword"), node.value("VNCProxyPassword")] }

    func log(_ message: String, _ level: LogEntry.Level = .info) {
        store?.log(Redactor.redact("[\(title)] \(message)", secrets: secrets), level)
    }

    /// Ejecuta la herramienta externa Pre/Post (PreExtApp/PostExtApp).
    func runExtApp(_ key: String) {
        let name = node.value(key)
        guard !name.isEmpty, let store, let tool = store.externalTools.first(where: { $0.displayName == name }) else { return }
        store.runExternalTool(tool, node: node, integrate: false)
    }
}

/// Opciones de "Connect with options".
struct ConnectOptions {
    var noCredentials = false
    var forceCiscoLegacy = false
    var panel: String? = nil
}

/// Vista genérica de estado para protocolos lanzados externamente (RDP/VNC/External App).
struct ExternalSessionStatusView: View {
    @ObservedObject var session: SessionController
    let icon: String
    let detail: String
    let actions: [(String, () -> Void)]

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: icon).font(.system(size: 48)).foregroundStyle(.secondary)
            Text(session.title).font(.title2.bold())
            Text(session.state.label).foregroundStyle(stateColor)
            Text(detail).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 520)
            HStack {
                ForEach(Array(actions.enumerated()), id: \.offset) { _, a in
                    Button(a.0, action: a.1)
                }
            }
        }
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    var stateColor: Color {
        switch session.state {
        case .connected: return .green
        case .failed: return .red
        case .connecting: return .orange
        default: return .secondary
        }
    }
}
