import Foundation

public enum ConfConsError: Error, LocalizedError, Equatable {
    case invalidXML(String)
    case notAConnectionsFile
    case passwordRequired
    case wrongPassword
    case unsupported(String)

    public var errorDescription: String? {
        switch self {
        case .invalidXML(let m): return "XML inválido: \(m)"
        case .notAConnectionsFile: return "El archivo no es un confCons.xml de mRemoteNG."
        case .passwordRequired: return "El archivo está protegido con contraseña maestra."
        case .wrongPassword: return "Contraseña maestra incorrecta."
        case .unsupported(let m): return "No soportado: \(m)"
        }
    }
}

/// Metadatos del nodo raíz `mrng:Connections`.
public struct ConfConsDocumentInfo: Equatable, Sendable {
    public var name = "Connections"
    public var confVersion: Double = 2.6
    public var encryptionEngine = "AES"
    public var blockCipherMode = "GCM"
    public var kdfIterations = 1000
    public var fullFileEncryption = false
    public var isProtected = false
    public var export = false
    public init() {}
}

public struct ConfConsParseResult {
    public let tree: ConnectionTree
    public let info: ConfConsDocumentInfo
    public let warnings: [String]
    /// Contraseña maestra usada (nil si el archivo usa la clave por defecto).
    public let masterPassword: String?
}

/// Importador de `confCons.xml` (mRemoteNG ConfVersion 0.x–2.8+).
public enum ConfConsParser {
    public static func parse(url: URL, password: String? = nil) throws -> ConfConsParseResult {
        try parse(data: Data(contentsOf: url), password: password)
    }

    public static func parse(data: Data, password: String? = nil) throws -> ConfConsParseResult {
        let doc: XMLDocument
        do { doc = try XMLDocument(data: data, options: [.nodePreserveWhitespace]) } catch {
            throw ConfConsError.invalidXML(error.localizedDescription)
        }
        guard let rootEl = doc.rootElement(), (rootEl.localName ?? rootEl.name) == "Connections" else {
            throw ConfConsError.notAConnectionsFile
        }
        let attrs = attributes(of: rootEl)
        var info = ConfConsDocumentInfo()
        info.name = attrs["name"] ?? "Connections"
        info.confVersion = Double(attrs["confversion"] ?? "") ?? 0
        info.export = parseBool(attrs["export"])
        info.fullFileEncryption = parseBool(attrs["fullfileencryption"])
        if let it = Int(attrs["kdfiterations"] ?? "") { info.kdfIterations = it }
        info.encryptionEngine = attrs["encryptionengine"] ?? (info.confVersion < 2.6 ? "" : "AES")
        info.blockCipherMode = attrs["blockciphermode"] ?? (info.confVersion < 2.6 ? "" : "GCM")

        let cryptor: MRemoteCryptor
        do {
            cryptor = try MRemoteCrypto.cryptor(engine: attrs["encryptionengine"], mode: attrs["blockciphermode"],
                                                iterations: info.kdfIterations, confVersion: info.confVersion)
        } catch { throw ConfConsError.unsupported(error.localizedDescription) }
        if info.confVersion < 2.6 && attrs["encryptionengine"] == nil {
            info.encryptionEngine = "Rijndael"; info.blockCipherMode = "CBC"
        }

        // Determinar la clave: por defecto "mR3m" salvo que Protected indique contraseña maestra.
        var key = MRemoteCrypto.defaultPassword
        var master: String? = nil
        if let prot = attrs["protected"], !prot.isEmpty {
            if let state = try? MRemoteCrypto.verifyProtected(prot, cryptor: cryptor, password: MRemoteCrypto.defaultPassword),
               state == .notProtected {
                info.isProtected = false
            } else {
                guard let pw = password, !pw.isEmpty else { throw ConfConsError.passwordRequired }
                guard (try? MRemoteCrypto.verifyProtected(prot, cryptor: cryptor, password: pw)) != nil else {
                    throw ConfConsError.wrongPassword
                }
                key = pw; master = pw; info.isProtected = true
            }
        }

        var warnings: [String] = []
        var nodeElements: [XMLElement]
        if info.fullFileEncryption {
            let content = rootEl.stringValue ?? ""
            let plain: String
            do { plain = try cryptor.decrypt(content, password: key) } catch { throw ConfConsError.wrongPassword }
            let inner: XMLDocument
            do { inner = try XMLDocument(xmlString: "<Root>\(plain)</Root>", options: []) } catch {
                throw ConfConsError.invalidXML("contenido descifrado: \(error.localizedDescription)")
            }
            nodeElements = inner.rootElement()?.elements(forName: "Node") ?? []
        } else {
            nodeElements = rootEl.elements(forName: "Node")
        }

        let tree = ConnectionTree()
        tree.root.name = info.name
        for el in nodeElements {
            tree.root.addChild(parseNode(el, cryptor: cryptor, key: key, warnings: &warnings))
        }
        return ConfConsParseResult(tree: tree, info: info, warnings: warnings, masterPassword: master)
    }

    static func parseNode(_ el: XMLElement, cryptor: MRemoteCryptor, key: String, warnings: inout [String]) -> ConnectionNode {
        let a = rawAttributes(of: el)
        let type = a.first { $0.key.lowercased() == "type" }?.value ?? "Connection"
        let kind: ConnectionNode.Kind = type.caseInsensitiveCompare("Container") == .orderedSame ? .container : .connection
        let id = a.first { $0.key.lowercased() == "id" }?.value ?? UUID().uuidString.lowercased()
        let expanded = parseBool(a.first { $0.key.lowercased() == "expanded" }?.value)
        let node = ConnectionNode(kind: kind, id: id, expanded: expanded)

        for (attrName, rawVal) in a {
            let lower = attrName.lowercased()
            if lower == "type" || lower == "id" || lower == "expanded" { continue }
            if let d = PropertySchema.byXml[lower] {
                var v = rawVal
                if d.isEncrypted, !v.isEmpty {
                    do { v = try cryptor.decrypt(v, password: key) } catch {
                        warnings.append("No se pudo descifrar \(d.xmlName) de '\(a["Name"] ?? id)'.")
                        v = ""
                    }
                }
                if d.kind == .bool { v = parseBool(v) ? "true" : "false" }
                node.setValue(d.key, v)
            } else if let d = PropertySchema.byInheritXml[lower] {
                node.setInherit(d.key, parseBool(rawVal))
            } else if lower.hasPrefix("inherit") {
                node.extraAttributes[attrName] = rawVal  // Inherit* desconocido
            } else {
                node.extraAttributes[attrName] = rawVal
            }
        }
        for child in el.elements(forName: "Node") {
            node.addChild(parseNode(child, cryptor: cryptor, key: key, warnings: &warnings))
        }
        return node
    }

    static func rawAttributes(of el: XMLElement) -> [String: String] {
        var out: [String: String] = [:]
        for at in el.attributes ?? [] {
            guard let n = at.localName ?? at.name, !(at.name ?? "").hasPrefix("xmlns") else { continue }
            out[n] = at.stringValue ?? ""
        }
        return out
    }

    static func attributes(of el: XMLElement) -> [String: String] {
        Dictionary(rawAttributes(of: el).map { ($0.key.lowercased(), $0.value) }, uniquingKeysWith: { a, _ in a })
    }

    static func parseBool(_ s: String?) -> Bool {
        guard let s = s?.trimmingCharacters(in: .whitespaces).lowercased() else { return false }
        return s == "true" || s == "1" || s == "yes"
    }
}
