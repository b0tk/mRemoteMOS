import Foundation

/// Exportador de `confCons.xml` compatible con mRemoteNG para Windows (AES-256-GCM, ConfVersion 2.6+).
public enum ConfConsSerializer {
    public struct Options: Sendable {
        public var masterPassword: String?
        public var kdfIterations: Int
        public var fullFileEncryption: Bool
        public var confVersion: String
        public var export: Bool

        public init(masterPassword: String? = nil, kdfIterations: Int = 1000, fullFileEncryption: Bool = false,
                    confVersion: String = "2.6", export: Bool = false) {
            self.masterPassword = (masterPassword?.isEmpty ?? true) ? nil : masterPassword
            self.kdfIterations = max(1000, kdfIterations)
            self.fullFileEncryption = fullFileEncryption
            self.confVersion = confVersion
            self.export = export
        }
    }

    public static func serialize(_ tree: ConnectionTree, options: Options) throws -> Data {
        let cryptor = AESGCMCryptor(iterations: options.kdfIterations)
        let key = options.masterPassword ?? MRemoteCrypto.defaultPassword
        let marker = options.masterPassword == nil ? MRemoteCrypto.notProtectedMarker : MRemoteCrypto.protectedMarker
        let protectedValue = try cryptor.encrypt(marker, password: key)

        var body = ""
        for c in tree.root.children { try writeNode(c, cryptor: cryptor, key: key, indent: 1, into: &body) }
        if options.fullFileEncryption {
            body = try cryptor.encrypt(body, password: key)
        }

        let rootName = tree.root.name.isEmpty ? "Connections" : tree.root.name
        var xml = "<?xml version=\"1.0\" encoding=\"utf-8\"?>\n"
        xml += "<mrng:Connections xmlns:mrng=\"http://mremoteng.org\" Name=\"\(esc(rootName))\" Export=\"\(options.export)\" "
        xml += "EncryptionEngine=\"AES\" BlockCipherMode=\"GCM\" KdfIterations=\"\(options.kdfIterations)\" "
        xml += "FullFileEncryption=\"\(options.fullFileEncryption)\" Protected=\"\(protectedValue)\" ConfVersion=\"\(options.confVersion)\">"
        xml += options.fullFileEncryption ? body : "\n" + body
        xml += "</mrng:Connections>\n"
        return Data(xml.utf8)
    }

    public static func write(_ tree: ConnectionTree, to url: URL, options: Options) throws {
        let data = try serialize(tree, options: options)
        // Escritura atómica + backup como mRemoteNG.
        let fm = FileManager.default
        if fm.fileExists(atPath: url.path) {
            let backup = url.appendingPathExtension("backup")
            try? fm.removeItem(at: backup)
            try? fm.copyItem(at: url, to: backup)
        }
        try data.write(to: url, options: .atomic)
    }

    static func writeNode(_ n: ConnectionNode, cryptor: AESGCMCryptor, key: String, indent: Int, into out: inout String) throws {
        let pad = String(repeating: "    ", count: indent)
        var parts: [String] = []
        parts.append("Name=\"\(esc(n.name))\"")
        parts.append("Type=\"\(n.kind == .container ? "Container" : "Connection")\"")
        if n.kind == .container { parts.append("Expanded=\"\(n.expanded)\"") }
        parts.append("Id=\"\(esc(n.id))\"")
        for d in PropertySchema.all where d.key != "Name" {
            // Solo escribimos atributos propios de macOS si tienen valor explícito.
            if d.category == .macOS && n.rawValue(d.key) == nil { continue }
            var v = n.rawValue(d.key) ?? d.defaultValue
            if d.isEncrypted { v = try cryptor.encrypt(v, password: key) }
            parts.append("\(d.xmlName)=\"\(esc(v))\"")
        }
        for (k, v) in n.extraAttributes.sorted(by: { $0.key < $1.key }) {
            parts.append("\(k)=\"\(esc(v))\"")
        }
        for d in PropertySchema.inheritable {
            guard let ix = d.inheritXml else { continue }
            if d.category == .macOS && !n.isInherited(d.key) { continue }
            parts.append("\(ix)=\"\(n.isInherited(d.key))\"")
        }
        let attrs = parts.joined(separator: " ")
        if n.kind == .container {
            out += "\(pad)<Node \(attrs)>\n"
            for c in n.children { try writeNode(c, cryptor: cryptor, key: key, indent: indent + 1, into: &out) }
            out += "\(pad)</Node>\n"
        } else {
            out += "\(pad)<Node \(attrs) />\n"
        }
    }

    static func esc(_ s: String) -> String {
        var r = ""
        r.reserveCapacity(s.count)
        for ch in s.unicodeScalars {
            switch ch {
            case "&": r += "&amp;"
            case "<": r += "&lt;"
            case ">": r += "&gt;"
            case "\"": r += "&quot;"
            case "\n": r += "&#xA;"
            case "\r": r += "&#xD;"
            case "\t": r += "&#x9;"
            default: r.unicodeScalars.append(ch)
            }
        }
        return r
    }
}
