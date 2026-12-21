import Foundation
import AppKit
import SwiftUI
import MremoteMOSCore

struct LogEntry: Identifiable {
    enum Level: String { case info = "Info", warning = "Warning", error = "Error" }
    let id = UUID()
    let date = Date()
    let level: Level
    let message: String
}

enum DockLayout: String, CaseIterable, Identifiable {
    case tabs = "Pestañas", splitHorizontal = "Split horizontal", splitVertical = "Split vertical"
    var id: String { rawValue }
}

struct PasswordPrompt: Identifiable {
    enum Purpose { case open(URL), importInto(URL, ConnectionNode) }
    let id = UUID()
    let purpose: Purpose
    var error: String?
    var fileName: String {
        switch purpose { case .open(let u), .importInto(let u, _): return u.lastPathComponent }
    }
}

/// Estado global de la aplicación (árbol, pestañas, paneles, filtro, Quick Connect, log y persistencia).

final class AppStore: ObservableObject {
    static let shared = AppStore()

    @Published private(set) var tree = ConnectionTree()
    @Published var revision = 0
    @Published var selectedNodeID: String?
    @Published var sessions: [SessionController] = []
    @Published var selectedSessionID: UUID?
    @Published var layout: DockLayout = .tabs
    @Published var logs: [LogEntry] = []
    @Published var filterText = ""
    @Published var externalTools: [ExternalTool] = []
    @Published private(set) var fileURL: URL = AppPaths.defaultConfCons
    @Published var docInfo = ConfConsDocumentInfo()
    @Published var dirty = false
    @Published var passwordPrompt: PasswordPrompt?
    @Published var showExternalTools = false
    @Published var showExport = false
    @Published var showConfig = true
    @Published var showNotifications = false  // se abre solo al haber errores o desde la barra de estado
    @Published var showConnections = true
    @Published var quickHistory: [String] = []
    @Published var searchFocusToken = 0
    @Published var renameToken = 0

    private(set) var masterPassword: String?
    private var loadedOK = false
    private var saveWork: DispatchWorkItem?

    private init() {
        LegacyMigration.run()
        Pref.registerDefaults()
        quickHistory = Pref.d.stringArray(forKey: Pref.quickHistory) ?? []
        loadExternalTools()
        if let last = Pref.d.string(forKey: Pref.lastFile), FileManager.default.fileExists(atPath: last) {
            open(url: URL(fileURLWithPath: last), silentPassword: true)
        } else if FileManager.default.fileExists(atPath: AppPaths.defaultConfCons.path) {
            open(url: AppPaths.defaultConfCons, silentPassword: true)
        } else {
            newFile(at: AppPaths.defaultConfCons)
        }
    }

    // MARK: - Log (Errors & Infos)

    func log(_ message: String, _ level: LogEntry.Level = .info) {
        logs.append(LogEntry(level: level, message: message))
        if logs.count > 2000 { logs.removeFirst(logs.count - 2000) }
        if level == .error { showNotifications = true }
    }

    // MARK: - Archivo

    var selectedNode: ConnectionNode? { selectedNodeID.flatMap { tree.find(id: $0) } }
    var isProtected: Bool { masterPassword != nil }

    func touch(save: Bool = true) {
        revision &+= 1
        if save { markDirty() }
    }

    func markDirty() {
        dirty = true
        guard Pref.bool(Pref.autoSave) else { return }
        saveWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.save() }
        saveWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: w)
    }

    func newFile(at url: URL) {
        let t = ConnectionTree()
        let folder = ConnectionNode(kind: .container, name: "Cisco")
        folder.setValue("Protocol", "SSH2"); folder.setValue("Port", "22")
        t.root.addChild(folder)
        tree = t
        fileURL = url
        docInfo = ConfConsDocumentInfo()
        masterPassword = nil
        loadedOK = true
        Pref.d.set(url.path, forKey: Pref.lastFile)
        save()
        touch(save: false)
        log("Nuevo archivo de conexiones: \(url.path)")
    }

    /// Abre (reemplaza) el archivo de conexiones actual.
    func open(url: URL, password: String? = nil, silentPassword: Bool = false) {
        var pw = password
        if pw == nil, Pref.bool(Pref.storeMasterInKeychain) { pw = Keychain.load(account: url.path) }
        do {
            let r = try ConfConsParser.parse(url: url, password: pw)
            saveWork?.cancel()
            tree = r.tree
            fileURL = url
            docInfo = r.info
            masterPassword = r.masterPassword
            loadedOK = true
            dirty = false
            selectedNodeID = nil
            Pref.d.set(url.path, forKey: Pref.lastFile)
            if let m = r.masterPassword, Pref.bool(Pref.storeMasterInKeychain) { Keychain.save(m, account: url.path) }
            r.warnings.forEach { log($0, .warning) }
            log("Cargado \(url.lastPathComponent): \(tree.allConnections.count) conexiones, \(tree.allContainers.count) carpetas (ConfVersion \(r.info.confVersion), \(r.info.encryptionEngine)-\(r.info.blockCipherMode)\(r.info.isProtected ? ", con contraseña maestra" : ""))")
            touch(save: false)
            if Pref.bool(Pref.openConnectionsOnStartup) { reopenLastSessions() }
        } catch ConfConsError.passwordRequired {
            passwordPrompt = PasswordPrompt(purpose: .open(url), error: nil)
        } catch ConfConsError.wrongPassword {
            passwordPrompt = PasswordPrompt(purpose: .open(url), error: "Contraseña incorrecta")
        } catch {
            log("No se pudo abrir \(url.lastPathComponent): \(error.localizedDescription)", .error)
            presentError("No se pudo abrir el archivo", error.localizedDescription)
            if !loadedOK {
                // Nunca sobrescribir un archivo que no se pudo leer: se trabaja en una copia local nueva.
                let alt = AppPaths.support.appendingPathComponent("confCons-local.xml")
                if url != alt, FileManager.default.fileExists(atPath: alt.path) { open(url: alt) } else { newFile(at: alt) }
            }
        }
    }

    /// Importa un confCons.xml dentro de la carpeta indicada (File ▸ Import ▸ mRemoteNG XML).
    func importXML(url: URL, into target: ConnectionNode? = nil, password: String? = nil) {
        let dest = (target?.isContainer == true ? target : target?.parent) ?? tree.root
        do {
            let r = try ConfConsParser.parse(url: url, password: password)
            let folder = ConnectionNode(kind: .container, name: url.deletingPathExtension().lastPathComponent)
            if dest === tree.root && tree.allNodes.isEmpty {
                for c in r.tree.root.children { tree.root.addChild(c) }
            } else if r.tree.root.children.count == 1, r.tree.root.children[0].isContainer {
                dest.addChild(r.tree.root.children[0])
            } else {
                for c in r.tree.root.children { folder.addChild(c) }
                dest.addChild(folder)
            }
            r.warnings.forEach { log($0, .warning) }
            log("Importado \(url.lastPathComponent): \(r.tree.allConnections.count) conexiones.")
            touch()
        } catch ConfConsError.passwordRequired {
            passwordPrompt = PasswordPrompt(purpose: .importInto(url, dest), error: nil)
        } catch ConfConsError.wrongPassword {
            passwordPrompt = PasswordPrompt(purpose: .importInto(url, dest), error: "Contraseña incorrecta")
        } catch {
            log("Error importando: \(error.localizedDescription)", .error)
            presentError("Error al importar", error.localizedDescription)
        }
    }

    func submitPassword(_ prompt: PasswordPrompt, _ password: String) {
        passwordPrompt = nil
        switch prompt.purpose {
        case .open(let u): open(url: u, password: password)
        case .importInto(let u, let n): importXML(url: u, into: n, password: password)
        }
    }

    func cancelPassword() {
        passwordPrompt = nil
        if !loadedOK {
            log("Apertura cancelada; usando archivo local nuevo.", .warning)
            let alt = AppPaths.support.appendingPathComponent("confCons-local.xml")
            if FileManager.default.fileExists(atPath: alt.path) { open(url: alt) } else { newFile(at: alt) }
        }
    }

    var saveOptions: ConfConsSerializer.Options {
        let ver = max(docInfo.confVersion, 2.6)
        return .init(masterPassword: masterPassword,
                     kdfIterations: masterPassword == nil ? max(docInfo.kdfIterations, 1000) : max(docInfo.kdfIterations, Pref.d.integer(forKey: Pref.kdfIterations)),
                     fullFileEncryption: docInfo.fullFileEncryption,
                     confVersion: String(format: "%.1f", ver))
    }

    func save() {
        saveWork?.cancel()
        guard loadedOK else { return }
        do {
            try ConfConsSerializer.write(tree, to: fileURL, options: saveOptions)
            dirty = false
        } catch {
            log("Error guardando \(fileURL.path): \(error.localizedDescription)", .error)
        }
    }

    func saveAs(url: URL) {
        fileURL = url
        loadedOK = true
        Pref.d.set(url.path, forKey: Pref.lastFile)
        save()
        log("Guardado como \(url.path)")
    }

    func export(to url: URL, subtree: ConnectionNode?, masterPassword: String?, fullFile: Bool, csv: Bool, includePasswords: Bool) {
        let t: ConnectionTree
        if let s = subtree, s.kind != .root {
            t = ConnectionTree()
            t.root.addChild(s.deepCopyPreservingIDs())
        } else { t = tree }
        do {
            if csv {
                try CSVConnections.export(t, includePasswords: includePasswords).write(to: url, atomically: true, encoding: .utf8)
            } else {
                let opts = ConfConsSerializer.Options(masterPassword: masterPassword, kdfIterations: Pref.d.integer(forKey: Pref.kdfIterations),
                                                      fullFileEncryption: fullFile, confVersion: "2.6", export: true)
                try ConfConsSerializer.serialize(t, options: opts).write(to: url, options: .atomic)
            }
            log("Exportado a \(url.path)")
        } catch {
            log("Error exportando: \(error.localizedDescription)", .error)
        }
    }

    func importCSV(url: URL) {
        do {
            let t = try CSVConnections.import(String(contentsOf: url, encoding: .utf8))
            let f = ConnectionNode(kind: .container, name: url.deletingPathExtension().lastPathComponent)
            for c in t.root.children { f.addChild(c) }
            tree.root.addChild(f)
            log("Importadas \(t.allConnections.count) conexiones desde CSV.")
            touch()
        } catch { log("Error importando CSV: \(error.localizedDescription)", .error) }
    }

    func importSSHConfig() {
        let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".ssh/config")
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { log("No se encontró ~/.ssh/config", .warning); return }
        let nodes = SSHConfigImporter.parse(text)
        let f = ConnectionNode(kind: .container, name: "SSH Config")
        nodes.forEach { f.addChild($0) }
        tree.root.addChild(f)
        log("Importados \(nodes.count) hosts de ~/.ssh/config")
        touch()
    }

    func setMasterPassword(_ pw: String?) {
        masterPassword = (pw?.isEmpty ?? true) ? nil : pw
        docInfo.isProtected = masterPassword != nil
        if let m = masterPassword, Pref.bool(Pref.storeMasterInKeychain) { Keychain.save(m, account: fileURL.path) }
        if masterPassword == nil { Keychain.delete(account: fileURL.path) }
        save()
        log(masterPassword == nil ? "Contraseña maestra eliminada (se usa la clave por defecto)." : "Contraseña maestra establecida.")
    }

    func setFullFileEncryption(_ on: Bool) { docInfo.fullFileEncryption = on; save() }

    // MARK: - Árbol

    func insertionTarget() -> (ConnectionNode, Int?) {
        guard let s = selectedNode else { return (tree.root, nil) }
        if s.isContainer { return (s, nil) }
        let p = s.parent ?? tree.root
        return (p, (p.children.firstIndex { $0 === s } ?? p.children.count - 1) + 1)
    }

    @discardableResult
    func newConnection() -> ConnectionNode {
        let (parent, idx) = insertionTarget()
        let n = ConnectionNode(kind: .connection, name: "New Connection")
        let proto = parent.kind == .container ? parent.value("Protocol") : "SSH2"
        n.setValue("Protocol", proto.isEmpty ? "SSH2" : proto)
        n.setValue("Port", String(ConnectionProtocol.parse(proto)?.defaultPort ?? 22))
        if parent.kind == .container {
            for k in ["Username", "Password", "Domain"] where !(parent.value(k)).isEmpty { n.setInherit(k, true) }
            if parent.bool("NMCiscoLegacy") { n.setInherit("NMCiscoLegacy", true) }
        }
        parent.addChild(n, at: idx)
        parent.expanded = true
        selectedNodeID = n.id
        touch()
        renameToken += 1
        return n
    }

    @discardableResult
    func newFolder() -> ConnectionNode {
        let (parent, idx) = insertionTarget()
        let f = ConnectionNode(kind: .container, name: "New Folder")
        f.setValue("Protocol", "SSH2"); f.setValue("Port", "22")
        parent.addChild(f, at: idx)
        parent.expanded = true
        selectedNodeID = f.id
        touch()
        renameToken += 1
        return f
    }

    func delete(_ node: ConnectionNode) {
        let a = NSAlert()
        a.messageText = node.isContainer ? "¿Eliminar la carpeta \"\(node.name)\" y todo su contenido?" : "¿Eliminar la conexión \"\(node.name)\"?"
        a.alertStyle = .warning
        a.addButton(withTitle: "Eliminar"); a.addButton(withTitle: "Cancelar")
        guard a.runModal() == .alertFirstButtonReturn else { return }
        tree.remove(node)
        if selectedNodeID == node.id { selectedNodeID = nil }
        touch()
    }

    func duplicate(_ node: ConnectionNode) {
        let d = tree.duplicate(node)
        selectedNodeID = d.id
        touch()
    }

    func move(_ node: ConnectionNode, into target: ConnectionNode, at index: Int?) {
        do { try tree.move(node, into: target, at: index); touch() } catch { log(error.localizedDescription, .warning) }
    }

    func moveUp(_ n: ConnectionNode) { tree.moveUp(n); touch() }
    func moveDown(_ n: ConnectionNode) { tree.moveDown(n); touch() }
    func sort(ascending: Bool) { tree.sort(selectedNode?.isContainer == true ? selectedNode : nil, ascending: ascending); touch() }

    func setValue(_ node: ConnectionNode, _ key: String, _ value: String) {
        guard node.rawValue(key) != value else { return }
        node.setValue(key, value)
        if key == "Protocol", let p = ConnectionProtocol.parse(value), p.defaultPort > 0 { node.setValue("Port", String(p.defaultPort)) }
        touch()
    }

    func setInherit(_ node: ConnectionNode, _ key: String, _ on: Bool) { node.setInherit(key, on); touch() }
    func setInheritAll(_ node: ConnectionNode, _ on: Bool) { node.setInheritAll(on); touch() }

    // MARK: - Sesiones

    func connect(_ node: ConnectionNode, options: ConnectOptions = ConnectOptions()) {
        if node.isContainer {
            for c in node.descendants where c.kind == .connection { connect(c, options: options) }
            return
        }
        let p = node.protocolType
        let s: SessionController
        switch p {
        case .ssh1, .ssh2: s = SSHTerminalSession(node: node, options: options, store: self)
        case .telnet: s = TelnetRawSerialSession(node: node, options: options, store: self, mode: .telnet)
        case .raw: s = TelnetRawSerialSession(node: node, options: options, store: self, mode: .raw)
        case .rlogin: s = TelnetRawSerialSession(node: node, options: options, store: self, mode: .rlogin)
        case .serial: s = TelnetRawSerialSession(node: node, options: options, store: self, mode: .serial)
        case .http, .https: s = WebSession(node: node, options: options, store: self)
        case .rdp: s = RDPSession(node: node, options: options, store: self)
        case .vnc: s = VNCSession(node: node, options: options, store: self)
        case .ica: s = ICASession(node: node, options: options, store: self)
        case .powerShell: s = PowerShellSession(node: node, options: options, store: self)
        case .intApp:
            let name = node.value("ExtApp")
            guard let tool = externalTools.first(where: { $0.displayName == name }) else {
                log("Ext. App '\(name)' no existe en External Tools", .error); return
            }
            runExternalTool(tool, node: node, integrate: true)
            return
        }
        open(session: s)
        rememberOpenSessions()
    }

    func open(session s: SessionController) {
        sessions.append(s)
        selectedSessionID = s.id
        s.connect()
    }

    func quickConnect(_ input: String, protocolName: String) {
        let raw = input.trimmingCharacters(in: .whitespaces)
        guard !raw.isEmpty else { return }
        let proto = ConnectionProtocol.parse(protocolName) ?? .ssh2
        let n = ConnectionNode(kind: .connection, name: raw)
        n.setValue("Protocol", proto.rawValue)
        var host = raw
        if proto != .http && proto != .https && proto != .serial {
            if let at = host.lastIndex(of: "@") { n.setValue("Username", String(host[..<at])); host = String(host[host.index(after: at)...]) }
            if host.filter({ $0 == ":" }).count == 1, let c = host.firstIndex(of: ":"), let port = Int(host[host.index(after: c)...]) {
                n.setValue("Port", String(port)); host = String(host[..<c])
            }
        }
        n.setValue("Hostname", host)
        if n.rawValue("Port") == nil { n.setValue("Port", String(proto.defaultPort)) }
        n.setValue("NMCiscoLegacy", Pref.bool(Pref.globalCiscoLegacy) ? "true" : "false")
        // Toma credenciales de una conexión existente con el mismo host si la hay.
        if let match = tree.allConnections.first(where: { $0.hostname.caseInsensitiveCompare(host) == .orderedSame }) {
            if n.rawValue("Username") == nil { n.setValue("Username", match.username) }
            if n.rawValue("Username") == match.username { n.setValue("Password", match.password) }
            n.setValue("NMCiscoLegacy", match.bool("NMCiscoLegacy") ? "true" : n.value("NMCiscoLegacy"))
        }
        let entry = "\(proto.rawValue)|\(raw)"
        quickHistory.removeAll { $0 == entry }
        quickHistory.insert(entry, at: 0)
        quickHistory = Array(quickHistory.prefix(25))
        Pref.d.set(quickHistory, forKey: Pref.quickHistory)
        connect(n)
    }

    func saveQuickConnect(_ s: SessionController) {
        guard tree.find(id: s.node.id) == nil else { return }
        let (parent, idx) = insertionTarget()
        parent.addChild(s.node, at: idx)
        selectedNodeID = s.node.id
        touch()
        log("Quick Connect guardado como '\(s.node.name)'")
    }

    var selectedSession: SessionController? { sessions.first { $0.id == selectedSessionID } }

    func select(session: SessionController) {
        selectedSessionID = session.id
        session.focus()
    }

    func closeSession(_ s: SessionController, confirm: Bool = true) {
        if confirm, Pref.bool(Pref.confirmCloseTab), s.state.isActive {
            let a = NSAlert()
            a.messageText = "¿Cerrar la conexión \"\(s.title)\"?"
            a.addButton(withTitle: "Cerrar"); a.addButton(withTitle: "Cancelar")
            guard a.runModal() == .alertFirstButtonReturn else { return }
        }
        s.close()
        if let i = sessions.firstIndex(where: { $0 === s }) {
            sessions.remove(at: i)
            if selectedSessionID == s.id {
                let next = sessions.isEmpty ? nil : sessions[min(i, sessions.count - 1)]
                selectedSessionID = next?.id
                next?.focus()
            }
        }
        rememberOpenSessions()
    }

    func closeAll() { sessions.forEach { $0.close() }; sessions.removeAll(); selectedSessionID = nil }

    func sessionStateChanged(_ s: SessionController) {
        objectWillChange.send()
        if Pref.bool(Pref.closeTabOnDisconnect), case .disconnected = s.state {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.closeSession(s, confirm: false) }
        }
    }

    func rememberOpenSessions() {
        Pref.d.set(sessions.compactMap { tree.find(id: $0.node.id)?.id }, forKey: Pref.lastOpenIDs)
    }

    func reopenLastSessions() {
        for id in Pref.d.stringArray(forKey: Pref.lastOpenIDs) ?? [] {
            if let n = tree.find(id: id), n.kind == .connection, !sessions.contains(where: { $0.node === n }) { connect(n) }
        }
    }

    var panels: [String] {
        var seen: [String] = []
        for s in sessions where !seen.contains(s.panel) { seen.append(s.panel) }
        return seen
    }

    // MARK: - External Tools

    func loadExternalTools() {
        if let d = try? Data(contentsOf: AppPaths.extApps), let t = try? ExternalToolsStore.parse(d) { externalTools = t }
        else { externalTools = ExternalTool.defaults; saveExternalTools() }
    }

    func saveExternalTools() {
        try? ExternalToolsStore.serialize(externalTools).write(to: AppPaths.extApps, options: .atomic)
    }

    func runExternalTool(_ tool: ExternalTool, node: ConnectionNode?, integrate: Bool = true) {
        if integrate && tool.tryIntegrate, let n = node ?? selectedNode {
            open(session: IntegratedToolSession(tool: tool, node: n, store: self))
            return
        }
        let n = node ?? selectedNode
        log("Ejecutando herramienta '\(tool.displayName)'" + (n.map { " sobre \($0.name)" } ?? ""))
        ExternalToolRunner.run(tool, node: n) { [weak self] code, out in
            guard let self else { return }
            let secrets = [n?.password ?? ""]
            if code != 0 { self.log("'\(tool.displayName)' terminó con código \(code): \(Redactor.redact(out, secrets: secrets))", .warning) }
            else if tool.waitForExit, !out.isEmpty { self.log("'\(tool.displayName)': \(Redactor.redact(out, secrets: secrets))") }
        }
    }

    // MARK: - Utilidades UI

    func presentError(_ title: String, _ message: String) {
        let a = NSAlert(); a.messageText = title; a.informativeText = message; a.alertStyle = .warning
        a.runModal()
    }

    func applyTerminalPreferences() {
        for s in sessions { (s as? TerminalSessionBase)?.applyPreferences() }
    }

    func shutdown() {
        rememberOpenSessions()
        if dirty { save() }
        closeAll()
        try? FileManager.default.removeItem(at: AppPaths.temp)
    }
}

extension ConnectionNode {
    /// Copia profunda manteniendo los Id (para exportar subárboles).
    func deepCopyPreservingIDs() -> ConnectionNode {
        let n = ConnectionNode(kind: kind, id: id, expanded: expanded)
        for (k, v) in values { n.setValue(k, v) }
        n.inheritance = inheritance
        n.extraAttributes = extraAttributes
        for c in children { n.addChild(c.deepCopyPreservingIDs()) }
        return n
    }
}
