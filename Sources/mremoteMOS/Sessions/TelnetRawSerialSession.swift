import Foundation
import AppKit
import Network
import SwiftTerm
import MremoteMOSCore

/// Telnet / RAW / Rlogin sobre TCP nativo (Network.framework) y consola Serie (/dev/cu.*) — sin binarios externos.
final class TelnetRawSerialSession: TerminalSessionBase, TerminalViewDelegate {
    enum Mode { case telnet, raw, rlogin, serial }

    let term = TerminalView(frame: NSRect(x: 0, y: 0, width: 800, height: 500))
    override var terminalView: TerminalView { term }
    let mode: Mode
    private var connection: NWConnection?
    private var negotiator = TelnetNegotiator()
    private var serialFD: Int32 = -1
    private var serialSource: DispatchSourceRead?
    private var rloginAckPending = false
    private let ioQueue = DispatchQueue(label: "mremotemos.tcp")

    init(node: ConnectionNode, options: ConnectOptions, store: AppStore, mode: Mode) {
        self.mode = mode
        super.init(node: node, options: options, store: store)
    }

    override func makeView() -> NSView {
        styleTerminal(term)
        term.terminalDelegate = self
        return TerminalContainerView(terminal: term)
    }

    override func connect() {
        _ = view
        guard !state.isActive else { return }
        prepareConnection(sendUsername: true)
        runExtApp("PreExtApp")
        mode == .serial ? openSerial() : openTCP()
    }

    // MARK: TCP
    private func openTCP() {
        let host = node.hostname.trimmingCharacters(in: .whitespaces)
        guard !host.isEmpty, let port = NWEndpoint.Port(rawValue: UInt16(clamping: node.port)) else {
            state = .failed("Host/puerto inválido"); log("Host o puerto inválido", .error); return
        }
        negotiator = TelnetNegotiator(terminalType: "XTERM", cols: term.getTerminal().cols, rows: term.getTerminal().rows)
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        tcp.connectionTimeout = 15
        tcp.enableKeepalive = true
        tcp.keepaliveIdle = 30
        let conn = NWConnection(host: NWEndpoint.Host(host), port: port, using: NWParameters(tls: nil, tcp: tcp))
        connection = conn
        state = .connecting
        log("Conectando \(mode == .telnet ? "Telnet" : mode == .raw ? "RAW" : "Rlogin") a \(host):\(node.port)…")
        term.feed(text: "Conectando a \(host):\(node.port)…\r\n")
        conn.stateUpdateHandler = { [weak self] st in
            DispatchQueue.main.async { self?.tcpState(st) }
        }
        conn.start(queue: ioQueue)
    }

    private func tcpState(_ st: NWConnection.State) {
        switch st {
        case .ready:
            state = .connected
            log("Conectado")
            if mode == .rlogin {
                rloginAckPending = true
                let local = NSUserName()
                let remote = username.isEmpty ? local : username
                var b: [UInt8] = [0]
                b += Array(local.utf8) + [0] + Array(remote.utf8) + [0] + Array("xterm/38400".utf8) + [0]
                write(b)
            }
            receive()
            focus()
        case .failed(let e):
            finish(error: e.localizedDescription)
        case .waiting(let e):
            log("Esperando red: \(e.localizedDescription)", .warning)
            if case .posix(let code) = e, code == .ECONNREFUSED { finish(error: "Conexión rechazada") }
        case .cancelled:
            if state.isActive { finish(error: nil) }
        default: break
        }
    }

    private func receive() {
        connection?.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, complete, error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let d = data, !d.isEmpty { self.incoming([UInt8](d)) }
                if complete { self.finish(error: nil); return }
                if let e = error { self.finish(error: e.localizedDescription); return }
                self.receive()
            }
        }
    }

    private func incoming(_ bytes: [UInt8]) {
        var data = bytes
        switch mode {
        case .telnet:
            let r = negotiator.receive(bytes)
            if !r.reply.isEmpty { write(r.reply) }
            data = r.data
        case .rlogin:
            if rloginAckPending, let f = data.first { rloginAckPending = false; if f == 0 { data.removeFirst() } }
        default: break
        }
        guard !data.isEmpty else { return }
        let slice = ArraySlice(data)
        term.feed(byteArray: slice)
        handleOutput(slice)
    }

    private func write(_ bytes: [UInt8]) {
        if mode == .serial {
            guard serialFD >= 0 else { return }
            bytes.withUnsafeBytes { p in _ = Darwin.write(serialFD, p.baseAddress, bytes.count) }
            return
        }
        connection?.send(content: Data(bytes), completion: .contentProcessed { [weak self] e in
            if let e { DispatchQueue.main.async { self?.log("Error de envío: \(e.localizedDescription)", .warning) } }
        })
    }

    override func sendRaw(_ bytes: [UInt8]) {
        guard state == .connected else { return }
        write(mode == .telnet ? TelnetNegotiator.encodeOutgoing(bytes) : bytes)
    }

    private func finish(error: String?) {
        guard state.isActive || state == .idle else { return }
        connection?.stateUpdateHandler = nil
        connection?.cancel(); connection = nil
        closeSerial()
        if let e = error {
            feedNotice("[mremoteMOS] Error: \(e)")
            state = .failed(e); log("Error: \(e)", .error)
        } else {
            feedNotice("[mremoteMOS] Conexión cerrada por el host remoto. Reconnect: ⇧⌘R")
            state = .disconnected(nil); log("Desconectado")
        }
        runExtApp("PostExtApp")
        fileLogger?.close(); fileLogger = nil
    }

    override func disconnect() {
        guard state.isActive else { return }
        connection?.stateUpdateHandler = nil
        connection?.cancel(); connection = nil
        closeSerial()
        state = .disconnected("por el usuario")
        feedNotice("[mremoteMOS] Desconectado.")
        log("Desconectado por el usuario")
    }

    // MARK: Serial (cable consola Cisco: 9600 8N1 por defecto)
    private func openSerial() {
        let path = node.hostname.trimmingCharacters(in: .whitespaces)
        let baud = node.port > 0 ? node.port : 9600
        state = .connecting
        let fd = open(path, O_RDWR | O_NOCTTY | O_NONBLOCK)
        guard fd >= 0 else {
            let e = String(cString: strerror(errno))
            state = .failed(e); log("No se pudo abrir \(path): \(e)", .error); feedNotice("[mremoteMOS] No se pudo abrir \(path): \(e)")
            return
        }
        var t = termios()
        tcgetattr(fd, &t)
        cfmakeraw(&t)
        cfsetspeed(&t, speed_t(baud))
        t.c_cflag |= tcflag_t(CS8 | CLOCAL | CREAD)
        t.c_cflag &= ~tcflag_t(PARENB | CSTOPB | CRTSCTS)
        t.c_iflag &= ~tcflag_t(IXON | IXOFF | IXANY)
        tcsetattr(fd, TCSANOW, &t)
        _ = ioctl(fd, TIOCEXCL)
        serialFD = fd
        let src = DispatchSource.makeReadSource(fileDescriptor: fd, queue: .main)
        src.setEventHandler { [weak self] in
            guard let self, self.serialFD >= 0 else { return }
            var buf = [UInt8](repeating: 0, count: 4096)
            let n = read(self.serialFD, &buf, buf.count)
            if n > 0 { self.incoming(Array(buf[0..<n])) }
            else if n == 0 || (n < 0 && errno != EAGAIN) { self.finish(error: n == 0 ? nil : String(cString: strerror(errno))) }
        }
        src.resume()
        serialSource = src
        state = .connected
        log("Puerto serie \(path) abierto a \(baud) baudios (8N1)")
        term.feed(text: "Conectado a \(path) @ \(baud) 8N1. Pulsa Enter para despertar la consola.\r\n")
        focus()
    }

    private func closeSerial() {
        serialSource?.cancel(); serialSource = nil
        if serialFD >= 0 { Darwin.close(serialFD); serialFD = -1 }
    }

    // MARK: TerminalViewDelegate
    func sizeChanged(source: TerminalView, newCols: Int, newRows: Int) {
        if mode == .telnet, state == .connected {
            let b = negotiator.resize(cols: newCols, rows: newRows)
            if !b.isEmpty { write(b) }
        }
    }
    func setTerminalTitle(source: TerminalView, title: String) {}
    func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}
    func send(source: TerminalView, data: ArraySlice<UInt8>) {
        var bytes = Array(data)
        if node.bool("NMBackspaceCtrlH") { bytes = bytes.map { $0 == 0x7F ? 0x08 : $0 } }
        sendRaw(bytes)
    }
    func scrolled(source: TerminalView, position: Double) {}
    func rangeChanged(source: TerminalView, startY: Int, endY: Int) {}
    func clipboardCopy(source: TerminalView, content: Data) {
        if let s = String(data: content, encoding: .utf8) {
            NSPasteboard.general.clearContents(); NSPasteboard.general.setString(s, forType: .string)
        }
    }
    func requestOpenLink(source: TerminalView, link: String, params: [String: String]) {
        if let u = URL(string: link) { NSWorkspace.shared.open(u) }
    }
    func bell(source: TerminalView) { NSSound.beep() }
    func iTermContent(source: TerminalView, content: ArraySlice<UInt8>) {}
    func clipboardRead(source: TerminalView) -> Data? { NSPasteboard.general.string(forType: .string)?.data(using: .utf8) }
}
