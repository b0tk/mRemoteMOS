import Foundation

/// Estado de una sesión (equivalente a los eventos de `ProtocolBase` de mRemoteNG).
public enum SessionState: Equatable, Sendable {
    case idle, connecting, connected
    case disconnected(String?)
    case failed(String)

    public var isActive: Bool { self == .connecting || self == .connected }

    public var label: String {
        switch self {
        case .idle: return "Inactiva"
        case .connecting: return "Conectando…"
        case .connected: return "Conectada"
        case .disconnected(let r): return "Desconectada" + (r.map { " (\($0))" } ?? "")
        case .failed(let r): return "Error: \(r)"
        }
    }
}

/// Interfaz común de todos los motores de sesión.
public protocol SessionProtocol: AnyObject {
    var node: ConnectionNode { get }
    var state: SessionState { get }
    var onStateChange: ((SessionState) -> Void)? { get set }
    func connect()
    func disconnect()
    func reconnect()
    /// Envía texto tal cual (para "Send text"/comandos) — no disponible en todos los protocolos.
    func send(text: String)
}

public extension SessionProtocol {
    func reconnect() { disconnect(); connect() }
    func send(text: String) {}
}

/// Elimina secretos de cualquier texto destinado a logs o a la consola de eventos.
public enum Redactor {
    public static let mask = "••••••"
    public static func redact(_ text: String, secrets: [String]) -> String {
        var out = text
        for s in secrets where !s.isEmpty { out = out.replacingOccurrences(of: s, with: mask) }
        return out
    }
}

/// Log de sesión a archivo (como el logging de PuTTY), sin contraseñas.
public final class SessionFileLogger {
    public let url: URL
    private let handle: FileHandle?
    private let queue = DispatchQueue(label: "mremotemos.sessionlog")
    private let secrets: [String]

    public init?(directory: URL, connectionName: String, secrets: [String]) {
        let fm = FileManager.default
        try? fm.createDirectory(at: directory, withIntermediateDirectories: true)
        let df = DateFormatter(); df.dateFormat = "yyyyMMdd-HHmmss"
        let safe = connectionName.replacingOccurrences(of: "[^A-Za-z0-9._-]", with: "_", options: .regularExpression)
        url = directory.appendingPathComponent("\(safe)-\(df.string(from: Date())).log")
        guard fm.createFile(atPath: url.path, contents: nil, attributes: [.posixPermissions: 0o600]) else { return nil }
        handle = try? FileHandle(forWritingTo: url)
        self.secrets = secrets
    }

    public func write(_ bytes: [UInt8]) {
        queue.async { [handle, secrets] in
            let text = String(decoding: bytes, as: UTF8.self)
            let clean = Redactor.redact(text, secrets: secrets)
            handle?.write(Data(clean.utf8))
        }
    }

    public func close() { queue.sync { try? handle?.close() } }
}
