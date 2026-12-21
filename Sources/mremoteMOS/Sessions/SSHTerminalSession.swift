import Foundation
import AppKit
import SwiftTerm
import MremoteMOSCore

/// LocalProcessTerminalView con ganchos para auto-login, log y ^H.
final class NMProcessTerminalView: LocalProcessTerminalView {
    var onData: ((ArraySlice<UInt8>) -> Void)?
    var backspaceCtrlH = false

    override func dataReceived(slice: ArraySlice<UInt8>) {
        super.dataReceived(slice: slice)
        onData?(slice)
    }

    override func send(source: TerminalView, data: ArraySlice<UInt8>) {
        if backspaceCtrlH, data.contains(0x7F) {
            super.send(source: source, data: ArraySlice(data.map { $0 == 0x7F ? 0x08 : $0 }))
        } else {
            super.send(source: source, data: data)
        }
    }
}

/// Sesión basada en un proceso local en PTY (forkpty): SSH (/usr/bin/ssh), PowerShell y herramientas integradas.
class LocalProcessSession: TerminalSessionBase, LocalProcessTerminalViewDelegate {
    let term = NMProcessTerminalView(frame: NSRect(x: 0, y: 0, width: 800, height: 500))
    override var terminalView: TerminalView { term }
    var exited = false

    override func makeView() -> NSView {
        styleTerminal(term)
        term.processDelegate = self
        term.onData = { [weak self] s in self?.handleOutput(s) }
        term.backspaceCtrlH = node.bool("NMBackspaceCtrlH")
        return TerminalContainerView(terminal: term)
    }

    /// Ejecutable + argumentos; nil si no se puede (ya se registró el error).
    func command() -> (String, [String])? { nil }
    var sendsUsernameOnPrompt: Bool { true }
    var logsCommandLine: Bool { true }

    override func connect() {
        _ = view
        guard let (exe, args) = command() else { return }
        prepareConnection(sendUsername: sendsUsernameOnPrompt)
        var env = Terminal.getEnvironmentVariables(termName: "xterm-256color")
        env.append("LANG=\(ProcessInfo.processInfo.environment["LANG"] ?? "en_US.UTF-8")")
        if let home = ProcessInfo.processInfo.environment["HOME"] { env.append("HOME=\(home)") }
        if let user = ProcessInfo.processInfo.environment["USER"] { env.append("USER=\(user)") }
        if let sock = ProcessInfo.processInfo.environment["SSH_AUTH_SOCK"] { env.append("SSH_AUTH_SOCK=\(sock)") }
        env.append("PATH=/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin")
        exited = false
        state = .connecting
        log(logsCommandLine ? "Conectando: \(exe) \(args.map(ShellWords.quote).joined(separator: " "))" : "Ejecutando herramienta…")
        runExtApp("PreExtApp")
        term.startProcess(executable: exe, args: args, environment: env, execName: (exe as NSString).lastPathComponent)
        if term.process.running { state = .connected; focus() } else { state = .failed("No se pudo iniciar \(exe)") }
    }

    override func disconnect() {
        guard term.process?.running == true else { return }
        term.terminate()
    }

    override func sendRaw(_ bytes: [UInt8]) {
        guard term.process?.running == true else { return }
        term.send(data: ArraySlice(bytes))
    }

    // MARK: LocalProcessTerminalViewDelegate
    func sizeChanged(source: LocalProcessTerminalView, newCols: Int, newRows: Int) {}
    func setTerminalTitle(source: LocalProcessTerminalView, title: String) {}
    func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}
    func processTerminated(source: TerminalView, exitCode: Int32?) {
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.exited else { return }
            self.exited = true
            // SwiftTerm entrega el status crudo de waitpid: decodificar WEXITSTATUS / señal.
            let raw = exitCode ?? -1
            let decoded: Int32? = raw < 0 ? nil : ((raw & 0x7F) == 0 ? (raw >> 8) & 0xFF : -(raw & 0x7F))
            let code = decoded.map { $0 < 0 ? "señal \(-$0)" : String($0) } ?? "?"
            self.feedNotice("[mremoteMOS] Sesión finalizada (código \(code)). Usa Reconnect (⇧⌘R) para reconectar.")
            self.state = .disconnected("código \(code)")
            self.log("Sesión finalizada (código \(code))", decoded == 0 ? .info : .warning)
            self.runExtApp("PostExtApp")
            self.fileLogger?.close(); self.fileLogger = nil
        }
    }
}

/// SSH / SSH2 (y SSH1 mapeado a OpenSSH) con perfil Cisco Legacy.
final class SSHTerminalSession: LocalProcessSession {
    override var sendsUsernameOnPrompt: Bool { false } // el usuario va en -l

    override func command() -> (String, [String])? {
        let ssh = Pref.string(Pref.sshPath).isEmpty ? "/usr/bin/ssh" : Pref.string(Pref.sshPath)
        guard FileManager.default.isExecutableFile(atPath: ssh) else {
            log("No se encuentra ssh en \(ssh)", .error); state = .failed("ssh no encontrado"); return nil
        }
        if node.hostname.isEmpty { log("Hostname vacío", .error); state = .failed("Hostname vacío"); return nil }
        if node.protocolType == .ssh1 { log("SSH1 no está soportado por OpenSSH moderno; se usará SSH2.", .warning) }
        let caps = SSHCapabilities.detect(sshPath: ssh)
        let n = node
        var args = SSHCommandBuilder.arguments(for: n, capabilities: caps,
                                               forceCiscoLegacy: options.forceCiscoLegacy || Pref.bool(Pref.globalCiscoLegacy))
        if options.noCredentials, let i = args.firstIndex(of: "-l") { args.removeSubrange(i...(i + 1)) }
        if n.bool("NMCiscoLegacy") || options.forceCiscoLegacy || Pref.bool(Pref.globalCiscoLegacy) {
            log("Perfil Cisco Legacy activo (KEX/HostKey/Ciphers antiguos habilitados).")
        }
        return (ssh, args)
    }
}

/// PowerShell remoto (requiere pwsh) — equivalente al protocolo PowerShell de mRemoteNG.
final class PowerShellSession: LocalProcessSession {
    override func command() -> (String, [String])? {
        let configured = Pref.string(Pref.pwshPath)
        guard let pwsh = AppPaths.findExecutable(configured.isEmpty ? ["pwsh"] : [configured, "pwsh"]) else {
            log("PowerShell (pwsh) no está instalado. Instálalo con: brew install --cask powershell", .error)
            state = .failed("pwsh no instalado"); return nil
        }
        var script = "Enter-PSSession -ComputerName '\(node.hostname.replacingOccurrences(of: "'", with: "''"))'"
        if node.port > 0 && node.port != 5985 { script += " -Port \(node.port)" }
        if !username.isEmpty {
            let u = node.domain.isEmpty ? username : "\(node.domain)\\\(username)"
            script += " -Credential (Get-Credential -UserName '\(u.replacingOccurrences(of: "'", with: "''"))' -Message 'mremoteMOS')"
        }
        return (pwsh, ["-NoExit", "-Command", script])
    }
}

/// Herramienta externa integrada en una pestaña (TryToIntegrate) o protocolo Ext. App.
final class IntegratedToolSession: LocalProcessSession {
    let tool: ExternalTool
    init(tool: ExternalTool, node: ConnectionNode, store: AppStore) {
        self.tool = tool
        super.init(node: node, options: ConnectOptions(), store: store)
        title = "\(tool.displayName): \(node.name)"
    }
    override func command() -> (String, [String])? {
        let p = ExternalToolArgumentParser(node: node)
        let line = ShellWords.quote(p.parse(tool.fileName)) + " " + p.parse(tool.arguments)
        var cmd = line
        if !tool.workingDir.isEmpty { cmd = "cd \(ShellWords.quote(p.parse(tool.workingDir))) && " + cmd }
        return ("/bin/zsh", ["-lc", cmd + (tool.waitForExit ? "; echo; read -k1 '?[Pulsa una tecla para cerrar]'" : "")])
    }
    override var logsCommandLine: Bool { false } // puede contener %PASSWORD%
    override func prepareConnection(sendUsername: Bool) {
        autoLogin = nil
        fileLogger = nil
    }
}
