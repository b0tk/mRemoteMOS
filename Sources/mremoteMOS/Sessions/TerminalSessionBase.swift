import Foundation
import AppKit
import SwiftTerm
import MremoteMOSCore

/// Contenedor NSView del terminal con estilo PuTTY/mRemoteNG.
final class TerminalContainerView: NSView {
    let terminal: TerminalView
    init(terminal: TerminalView) {
        self.terminal = terminal
        super.init(frame: NSRect(x: 0, y: 0, width: 800, height: 500))
        wantsLayer = true
        terminal.translatesAutoresizingMaskIntoConstraints = false
        addSubview(terminal)
        NSLayoutConstraint.activate([
            terminal.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            terminal.trailingAnchor.constraint(equalTo: trailingAnchor),
            terminal.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            terminal.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }
    required init?(coder: NSCoder) { fatalError() }
}

/// Funciones comunes a sesiones de terminal: apariencia, auto-login, comandos de apertura y log a archivo.
class TerminalSessionBase: SessionController {
    var autoLogin: AutoLoginDetector?
    var fileLogger: SessionFileLogger?
    var terminalView: TerminalView { fatalError("override") }

    func styleTerminal(_ t: TerminalView) {
        let s = TerminalScheme.current
        t.font = TerminalScheme.font
        t.nativeBackgroundColor = s.background
        t.nativeForegroundColor = s.foreground
        t.caretColor = s.caret
        t.optionAsMetaKey = false
    }

    func applyPreferences() {
        styleTerminal(terminalView)
    }

    /// Prepara el auto-login y el log para una nueva conexión.
    func prepareConnection(sendUsername: Bool) {
        let cmds = node.value("OpeningCommand")
            .replacingOccurrences(of: "\\n", with: "\n")
            .components(separatedBy: .newlines)
        if node.bool("NMAutoLogin") || !cmds.joined().isEmpty {
            let auto = node.bool("NMAutoLogin")
            autoLogin = AutoLoginDetector(username: auto && sendUsername ? username : "", password: auto ? password : "", openingCommands: cmds)
        } else { autoLogin = nil }
        fileLogger?.close(); fileLogger = nil
        if node.bool("NMSessionLog") || Pref.bool(Pref.sessionLogging) {
            let dir = URL(fileURLWithPath: Pref.string(Pref.logDirectory))
            fileLogger = SessionFileLogger(directory: dir, connectionName: title, secrets: secrets)
            if let f = fileLogger { log("Log de sesión: \(f.url.path)") }
        }
    }

    /// Procesa salida recibida (después de mostrarla).
    func handleOutput(_ bytes: ArraySlice<UInt8>) {
        fileLogger?.write(Array(bytes))
        guard var det = autoLogin, !det.isFinished else { return }
        let toSend = det.feed(String(decoding: bytes, as: UTF8.self))
        autoLogin = det
        for (i, s) in toSend.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05 + Double(i) * 0.25) { [weak self] in
                self?.sendRaw(Array(s.utf8))
            }
        }
    }

    func sendRaw(_ bytes: [UInt8]) {}

    override func send(text: String) {
        sendRaw(Array(text.replacingOccurrences(of: "\n", with: "\r").utf8))
    }

    override func focus() {
        DispatchQueue.main.async { [weak self] in
            guard let self, let w = self.terminalView.window else { return }
            w.makeFirstResponder(self.terminalView)
        }
    }

    func feedNotice(_ text: String) {
        terminalView.feed(text: "\r\n\u{1B}[1;33m\(text)\u{1B}[0m\r\n")
    }

    override func close() {
        super.close()
        fileLogger?.close(); fileLogger = nil
    }
}
