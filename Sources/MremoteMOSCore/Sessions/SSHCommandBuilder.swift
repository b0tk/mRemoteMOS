import Foundation

/// Algoritmos soportados por el binario ssh local (`ssh -Q ...`).
public struct SSHCapabilities: Equatable, Sendable {
    public var kex: [String]
    public var ciphers: [String]
    public var keys: [String]
    public var macs: [String]

    public init(kex: [String], ciphers: [String], keys: [String], macs: [String]) {
        self.kex = kex; self.ciphers = ciphers; self.keys = keys; self.macs = macs
    }

    public static func parse(kex: String, ciphers: String, keys: String, macs: String) -> SSHCapabilities {
        func l(_ s: String) -> [String] { s.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }
        return SSHCapabilities(kex: l(kex), ciphers: l(ciphers), keys: l(keys), macs: l(macs))
    }

    /// Consulta el binario ssh (resultado cacheado por proceso).
    public static func detect(sshPath: String = "/usr/bin/ssh") -> SSHCapabilities {
        if let c = cache.value(for: sshPath) { return c }
        func q(_ what: String) -> String {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: sshPath)
            p.arguments = ["-Q", what]
            let pipe = Pipe(); p.standardOutput = pipe; p.standardError = Pipe()
            do { try p.run() } catch { return "" }
            let d = pipe.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            return String(decoding: d, as: UTF8.self)
        }
        let c = parse(kex: q("kex"), ciphers: q("cipher"), keys: q("key"), macs: q("mac"))
        cache.set(c, for: sshPath)
        return c
    }

    private final class Cache: @unchecked Sendable {
        private var store: [String: SSHCapabilities] = [:]
        private let lock = NSLock()
        func value(for k: String) -> SSHCapabilities? { lock.lock(); defer { lock.unlock() }; return store[k] }
        func set(_ v: SSHCapabilities, for k: String) { lock.lock(); store[k] = v; lock.unlock() }
    }
    private static let cache = Cache()
}

/// Construye los argumentos de `/usr/bin/ssh` para un nodo (sin incluir nunca la contraseña).
public enum SSHCommandBuilder {
    public static let legacyKex = ["diffie-hellman-group1-sha1", "diffie-hellman-group14-sha1", "diffie-hellman-group-exchange-sha1"]
    public static let legacyHostKeys = ["ssh-rsa", "ssh-dss"]
    public static let legacyCiphers = ["aes128-cbc", "aes192-cbc", "aes256-cbc", "3des-cbc"]
    public static let legacyMacs = ["hmac-sha1", "hmac-md5"]

    public static func arguments(for node: ConnectionNode, capabilities: SSHCapabilities, forceCiscoLegacy: Bool = false) -> [String] {
        var a: [String] = []
        a += ["-p", String(node.port)]
        let user = node.username
        if !user.isEmpty { a += ["-l", user] }
        var strict = node.value("NMStrictHostKey")
        if strict.isEmpty { strict = "accept-new" }
        a += ["-o", "StrictHostKeyChecking=\(strict)"]
        if let ka = Int(node.value("NMKeepAlive")), ka > 0 { a += ["-o", "ServerAliveInterval=\(ka)"] }
        if node.bool("NMCiscoLegacy") || forceCiscoLegacy {
            a += legacyOptions(capabilities)
        }
        let extra = node.value("SSHOptions").trimmingCharacters(in: .whitespaces)
        if !extra.isEmpty { a += ShellWords.split(extra) }
        a.append(node.hostname)
        return a
    }

    public static func legacyOptions(_ caps: SSHCapabilities) -> [String] {
        var a: [String] = []
        let kex = legacyKex.filter(caps.kex.contains)
        let hk = legacyHostKeys.filter(caps.keys.contains)
        let ci = legacyCiphers.filter(caps.ciphers.contains)
        let mac = legacyMacs.filter(caps.macs.contains)
        if !kex.isEmpty { a += ["-o", "KexAlgorithms=+" + kex.joined(separator: ",")] }
        if !hk.isEmpty {
            a += ["-o", "HostKeyAlgorithms=+" + hk.joined(separator: ",")]
            a += ["-o", "PubkeyAcceptedAlgorithms=+" + hk.joined(separator: ",")]
        }
        if !ci.isEmpty { a += ["-o", "Ciphers=+" + ci.joined(separator: ",")] }
        if !mac.isEmpty { a += ["-o", "MACs=+" + mac.joined(separator: ",")] }
        return a
    }
}

/// Tokenizador estilo shell (comillas simples/dobles y escapes).
public enum ShellWords {
    public static func split(_ s: String) -> [String] {
        var out: [String] = []
        var cur = ""
        var has = false
        var it = Array(s)
        var i = 0
        enum Q { case none, single, double }
        var q = Q.none
        while i < it.count {
            let c = it[i]
            switch q {
            case .none:
                if c == " " || c == "\t" || c == "\n" {
                    if has { out.append(cur); cur = ""; has = false }
                } else if c == "'" { q = .single; has = true }
                else if c == "\"" { q = .double; has = true }
                else if c == "\\", i + 1 < it.count { i += 1; cur.append(it[i]); has = true }
                else { cur.append(c); has = true }
            case .single:
                if c == "'" { q = .none } else { cur.append(c) }
            case .double:
                if c == "\"" { q = .none }
                else if c == "\\", i + 1 < it.count, "\"\\$`".contains(it[i + 1]) { i += 1; cur.append(it[i]) }
                else { cur.append(c) }
            }
            i += 1
        }
        if has { out.append(cur) }
        it.removeAll()
        return out
    }

    public static func quote(_ s: String) -> String {
        if s.isEmpty { return "''" }
        let safe = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_@%+=:,./-")
        if s.unicodeScalars.allSatisfy(safe.contains) { return s }
        return "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
