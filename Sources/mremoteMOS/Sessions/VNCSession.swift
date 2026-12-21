import Foundation
import AppKit
import SwiftUI
import MremoteMOSCore

/// VNC: abre `vnc://` con Compartir Pantalla de macOS (cliente RFB nativo del sistema).
final class VNCSession: SessionController {
    override func makeView() -> NSView {
        NSHostingView(rootView: ExternalSessionStatusView(session: self, icon: "rectangle.on.rectangle",
            detail: "VNC a \(node.hostname):\(node.port) mediante Compartir Pantalla (Screen Sharing) de macOS.\nView Only: \(node.bool("VNCViewOnly") ? "sí" : "no").",
            actions: [("Reconectar", { [weak self] in self?.connect() })]))
    }

    override func connect() {
        _ = view
        var c = URLComponents()
        c.scheme = "vnc"
        c.host = node.hostname
        c.port = node.port
        if !username.isEmpty { c.user = username }
        if !password.isEmpty { c.password = password }
        guard let url = c.url else { state = .failed("URL VNC inválida"); return }
        runExtApp("PreExtApp")
        if NSWorkspace.shared.open(url) {
            state = .connected; log("Abierto en Compartir Pantalla")
        } else {
            state = .failed("No se pudo abrir vnc://"); log("No se pudo abrir vnc://", .error)
        }
    }

    override func disconnect() { if state.isActive { state = .disconnected(nil) } }
}
