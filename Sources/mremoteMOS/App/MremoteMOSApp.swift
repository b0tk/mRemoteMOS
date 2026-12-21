import SwiftUI
import AppKit
import MremoteMOSCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        Appearance.apply(Pref.string(Pref.theme))
        scheduleDebugSnapshots()
    }

    /// Depuración opt-in: `defaults write local.mremotemos.app debugSnapshotPath /ruta/base` guarda capturas PNG
    /// de la ventana principal (la propia app se renderiza; no requiere permiso de Grabación de Pantalla).
    private func scheduleDebugSnapshots() {
        guard let base = UserDefaults.standard.string(forKey: "debugSnapshotPath"), !base.isEmpty else { return }
        for (i, delay) in [6.0, 12.0].enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                guard let w = NSApp.windows.first(where: { $0.isVisible && $0.contentView != nil && $0.title.hasPrefix("mremoteMOS") }),
                      let v = w.contentView?.superview ?? w.contentView,
                      let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return }
                v.cacheDisplay(in: v.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(base)-\(i).png"))
                var info = ""
                for s in AppStore.shared.sessions {
                    info += "[\(s.title)] state=\(s.state.label) frame=\(NSStringFromRect(s.view.frame)) window=\(s.view.window != nil)\n"
                    if let t = (s as? TerminalSessionBase)?.terminalView {
                        let term = t.getTerminal()
                        for r in 0..<min(term.rows, 12) {
                            let line = term.getLine(row: r)?.translateToString(trimRight: true) ?? ""
                            if !line.isEmpty { info += "   | \(line)\n" }
                        }
                    }
                }
                try? info.write(toFile: "\(base)-\(i).txt", atomically: true, encoding: .utf8)
            }
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let store = AppStore.shared
        let active = store.sessions.filter { $0.state.isActive }.count
        if active > 0, Pref.bool(Pref.confirmCloseTab) {
            let a = NSAlert()
            a.messageText = "Hay \(active) conexión(es) activa(s). ¿Salir de mremoteMOS?"
            a.addButton(withTitle: "Salir"); a.addButton(withTitle: "Cancelar")
            if a.runModal() != .alertFirstButtonReturn { return .terminateCancel }
        }
        store.shutdown()
        return .terminateNow
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func application(_ application: NSApplication, open urls: [URL]) {
        for u in urls where u.pathExtension.lowercased() == "xml" { AppStore.shared.open(url: u) }
    }
}

@main
struct MremoteMOSApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var store = AppStore.shared

    var body: some Scene {
        Window("mremoteMOS", id: "main") {
            MainWindowView()
                .environmentObject(store)
                .frame(minWidth: 560, minHeight: 420)
                .navigationTitle("mremoteMOS")
                .navigationSubtitle("\(store.fileURL.lastPathComponent)\(store.dirty ? " — editado" : "")")
        }
        .windowToolbarStyle(.unified(showsTitle: true))
        .defaultSize(width: 1400, height: 860)
        .commands { MremoteMOSCommands(store: store) }

        Settings { PreferencesView() }
    }
}

struct MremoteMOSCommands: Commands {
    @ObservedObject var store: AppStore

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Nueva conexión") { store.newConnection() }.keyboardShortcut("n")
            Button("Nueva carpeta") { store.newFolder() }.keyboardShortcut("n", modifiers: [.command, .shift])
            Divider()
            Button("Nuevo archivo de conexiones…") { FileActions.newFile() }
            Button("Abrir archivo de conexiones…") { FileActions.openFile() }.keyboardShortcut("o")
        }
        CommandGroup(replacing: .saveItem) {
            Button("Guardar") { store.save() }.keyboardShortcut("s")
            Button("Guardar como…") { FileActions.saveAs() }.keyboardShortcut("s", modifiers: [.command, .shift])
            Divider()
            Button("Cerrar pestaña") {
                if let s = store.selectedSession { store.closeSession(s) } else { NSApp.keyWindow?.performClose(nil) }
            }.keyboardShortcut("w")
        }
        CommandGroup(replacing: .importExport) {
            Menu("Importar") {
                Button("Desde mRemoteNG XML (confCons.xml)…") { FileActions.importXML() }.keyboardShortcut("i")
                Button("Desde CSV…") { FileActions.importCSV() }
                Button("Desde ~/.ssh/config") { store.importSSHConfig() }
            }
            Button("Exportar…") { store.showExport = true }.keyboardShortcut("e")
        }
        CommandGroup(after: .textEditing) {
            Button("Buscar conexión") { store.showConnections = true; store.searchFocusToken += 1 }.keyboardShortcut("f")
        }
        CommandMenu("Conexión") {
            Button("Conectar") { if let n = store.selectedNode { store.connect(n) } }
                .keyboardShortcut(.return, modifiers: .command).disabled(store.selectedNode == nil)
            Button("Conectar (Cisco Legacy)") { if let n = store.selectedNode { store.connect(n, options: .init(forceCiscoLegacy: true)) } }
                .disabled(store.selectedNode == nil)
            Button("Conectar sin credenciales") { if let n = store.selectedNode { store.connect(n, options: .init(noCredentials: true)) } }
                .disabled(store.selectedNode == nil)
            Divider()
            Button("Reconectar") { store.selectedSession?.reconnect() }.keyboardShortcut("r", modifiers: [.command, .shift])
            Button("Desconectar") { store.selectedSession?.disconnect() }.keyboardShortcut("d", modifiers: [.command, .shift])
            Divider()
            Button("Duplicar") { if let n = store.selectedNode { store.duplicate(n) } }.keyboardShortcut("d").disabled(store.selectedNode == nil)
            Button("Renombrar") { store.renameToken += 1 }.disabled(store.selectedNode == nil)
            Button("Eliminar") { if let n = store.selectedNode { store.delete(n) } }.disabled(store.selectedNode == nil)
            Divider()
            Button("Pestaña siguiente") { cycle(1) }.keyboardShortcut("]", modifiers: [.command, .shift])
            Button("Pestaña anterior") { cycle(-1) }.keyboardShortcut("[", modifiers: [.command, .shift])
        }
        CommandGroup(after: .sidebar) {
            Toggle("Barra de conexiones", isOn: $store.showConnections).keyboardShortcut("1", modifiers: [.command, .option])
            Toggle("Propiedades", isOn: $store.showConfig).keyboardShortcut("2", modifiers: [.command, .option])
            Toggle("Registro", isOn: $store.showNotifications).keyboardShortcut("3", modifiers: [.command, .option])
            Picker("Disposición", selection: $store.layout) {
                ForEach(DockLayout.allCases) { Text($0.rawValue).tag($0) }
            }
        }
        CommandMenu("Herramientas") {
            Button("External Tools…") { store.showExternalTools = true }
            ForEach(store.externalTools) { t in
                Button(t.displayName) { store.runExternalTool(t, node: store.selectedNode) }
            }
            Divider()
            Button("Abrir carpeta de datos") { NSWorkspace.shared.open(AppPaths.support) }
        }
    }

    func cycle(_ d: Int) {
        guard !store.sessions.isEmpty else { return }
        let i = store.sessions.firstIndex { $0.id == store.selectedSessionID } ?? 0
        let n = (i + d + store.sessions.count) % store.sessions.count
        store.select(session: store.sessions[n])
    }
}
