import Foundation
import AppKit
import SwiftUI
import MremoteMOSCore

/// RDP: usa `xfreerdp3`/`xfreerdp` si está instalado (credenciales vía /args-from:env, nunca en argv)
/// o genera un `.rdp` temporal y lo abre con Windows App / Microsoft Remote Desktop.
final class RDPSession: SessionController {
    private var process: Process?
    private var tempFile: URL?
    private var detail = ""

    override func makeView() -> NSView {
        NSHostingView(rootView: ExternalSessionStatusView(session: self, icon: "display", detail: detailText, actions: [
            ("Reconectar", { [weak self] in self?.reconnect() }),
            ("Desconectar", { [weak self] in self?.disconnect() }),
        ]))
    }

    var detailText: String {
        "RDP a \(node.hostname):\(node.port). La sesión se abre en una ventana nativa de \(clientName)."
    }

    var freeRDPPath: String? {
        let pref = Pref.string(Pref.rdpClient)
        if pref == "windowsapp" { return nil }
        let configured = Pref.string(Pref.freerdpPath)
        return AppPaths.findExecutable((configured.isEmpty ? [] : [configured]) + ["xfreerdp3", "xfreerdp", "sdl-freerdp3", "sdl-freerdp"])
    }

    var windowsApp: URL? {
        for id in ["com.microsoft.rdc.macos", "com.microsoft.rdc.mac"] {
            if let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) { return u }
        }
        return nil
    }

    var clientName: String { freeRDPPath != nil ? "FreeRDP" : (windowsApp?.deletingPathExtension().lastPathComponent ?? "Windows App") }

    override func connect() {
        _ = view
        guard !node.hostname.isEmpty else { state = .failed("Hostname vacío"); return }
        runExtApp("PreExtApp")
        if let fr = freeRDPPath { launchFreeRDP(fr) } else { launchRDPFile() }
    }

    private func launchFreeRDP(_ path: String) {
        var args = RDPFileBuilder.freeRDPArguments(for: node)
        if options.noCredentials { args.removeAll { $0.hasPrefix("/u:") || $0.hasPrefix("/d:") } }
        if !password.isEmpty { args.append("/p:\(password)") }
        if node.value("RDGatewayUsageMethod") != "Never", node.value("RDGatewayUseConnectionCredentials") == "No",
           !node.value("RDGatewayPassword").isEmpty {
            if let i = args.firstIndex(where: { $0.hasPrefix("/gateway:") }) { args[i] += ",p:\(node.value("RDGatewayPassword"))" }
        }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        var env = ProcessInfo.processInfo.environment
        env["NMREMOTE_RDP_ARGS"] = args.joined(separator: "\n")
        p.environment = env
        p.arguments = ["/args-from:env:NMREMOTE_RDP_ARGS"]
        let err = Pipe(); p.standardError = err; p.standardOutput = Pipe()
        p.terminationHandler = { [weak self] proc in
            DispatchQueue.main.async {
                guard let self else { return }
                let code = proc.terminationStatus
                self.state = code == 0 ? .disconnected(nil) : .failed("FreeRDP salió con código \(code)")
                self.log("FreeRDP finalizó (código \(code))", code == 0 ? .info : .warning)
                self.runExtApp("PostExtApp")
            }
        }
        do {
            try p.run()
            process = p
            state = .connected
            log("FreeRDP iniciado (\(path))")
        } catch {
            state = .failed(error.localizedDescription); log("No se pudo iniciar FreeRDP: \(error.localizedDescription)", .error)
        }
    }

    private func launchRDPFile() {
        guard let app = windowsApp else {
            state = .failed("Sin cliente RDP")
            log("No hay cliente RDP: instala 'Windows App' (App Store) o FreeRDP (brew install freerdp).", .error)
            return
        }
        let url = AppPaths.temp.appendingPathComponent("\(UUID().uuidString).rdp")
        do {
            try RDPFileBuilder.rdpFile(for: options.noCredentials ? strippedNode() : node).write(to: url, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        } catch { state = .failed(error.localizedDescription); return }
        tempFile = url
        let cfg = NSWorkspace.OpenConfiguration()
        cfg.activates = true
        NSWorkspace.shared.open([url], withApplicationAt: app, configuration: cfg) { [weak self] _, error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let e = error { self.state = .failed(e.localizedDescription); self.log(e.localizedDescription, .error); return }
                self.state = .connected
                self.log("Abierto en \(app.deletingPathExtension().lastPathComponent). (Windows App no admite contraseña en .rdp: se pedirá o usará la guardada.)")
                if !self.password.isEmpty {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(self.password, forType: .string)
                    self.log("Contraseña copiada al portapapeles (se borrará en 45 s).")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 45) {
                        if NSPasteboard.general.string(forType: .string) == self.password { NSPasteboard.general.clearContents() }
                    }
                }
            }
        }
        // El .rdp se borra tras ser leído por el cliente (y siempre al cerrar la pestaña).
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in self?.cleanupTemp() }
    }

    private func strippedNode() -> ConnectionNode {
        let n = node.deepCopy(); n.setValue("Username", ""); n.setValue("Domain", ""); n.setInherit("Username", false); n.setInherit("Domain", false)
        return n
    }

    private func cleanupTemp() {
        if let t = tempFile { try? FileManager.default.removeItem(at: t); tempFile = nil }
    }

    override func disconnect() {
        if let p = process, p.isRunning { p.terminate() }
        process = nil
        if state.isActive { state = .disconnected("por el usuario") }
    }

    override func close() {
        disconnect()
        cleanupTemp()
    }
}

/// ICA (Citrix): abre Citrix Workspace si está instalado.
final class ICASession: SessionController {
    override func makeView() -> NSView {
        NSHostingView(rootView: ExternalSessionStatusView(session: self, icon: "server.rack",
            detail: "ICA requiere Citrix Workspace para macOS. Se genera un archivo .ica temporal.", actions: [("Reintentar", { [weak self] in self?.connect() })]))
    }

    override func connect() {
        _ = view
        guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.citrix.receiver.icaviewer.mac")
                ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.citrix.receiver.nomas") else {
            state = .failed("Citrix Workspace no instalado"); log("Citrix Workspace no está instalado.", .error); return
        }
        let ica = "[WFClient]\r\nVersion=2\r\n[ApplicationServers]\r\n\(node.name)=\r\n[\(node.name)]\r\nAddress=\(node.hostname):\(node.port)\r\nUsername=\(username)\r\nDomain=\(node.domain)\r\nTWIMode=Off\r\n"
        let url = AppPaths.temp.appendingPathComponent("\(UUID().uuidString).ica")
        try? ica.write(to: url, atomically: true, encoding: .utf8)
        NSWorkspace.shared.open([url], withApplicationAt: app, configuration: .init()) { _, _ in }
        state = .connected
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { try? FileManager.default.removeItem(at: url) }
    }
}
