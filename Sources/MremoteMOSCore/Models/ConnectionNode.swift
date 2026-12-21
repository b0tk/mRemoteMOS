import Foundation

/// Nodo del árbol de conexiones (Root / Container / Connection) con todas las propiedades
/// de `ConnectionInfo` de mRemoteNG y su configuración de herencia (`InheritanceConfig`).
public final class ConnectionNode: Identifiable, Hashable {
    public enum Kind: String, Sendable { case root = "Root", container = "Container", connection = "Connection" }

    public var id: String
    public var kind: Kind
    public var expanded: Bool
    public internal(set) weak var parent: ConnectionNode?
    public internal(set) var children: [ConnectionNode] = []

    /// Valores en claro (contraseñas ya descifradas) por clave lógica de `PropertySchema`.
    public internal(set) var values: [String: String] = [:]
    /// Configuración de herencia (InheritanceConfig): claves con Inherit* = true.
    public var inheritance = InheritanceConfig()
    /// Atributos XML desconocidos preservados para round-trip.
    public var extraAttributes: [String: String] = [:]

    public init(kind: Kind, name: String = "", id: String = UUID().uuidString.lowercased(), expanded: Bool = true) {
        self.kind = kind
        self.id = id
        self.expanded = expanded
        if !name.isEmpty { values["Name"] = name }
    }

    public static func == (a: ConnectionNode, b: ConnectionNode) -> Bool { a === b }
    public func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }

    // MARK: - Valores

    public var name: String {
        get { values["Name"] ?? "" }
        set { values["Name"] = newValue }
    }

    /// Valor almacenado localmente (sin herencia ni defaults).
    public func rawValue(_ key: String) -> String? { values[key] }

    public func setValue(_ key: String, _ value: String?) {
        if let v = value { values[key] = v } else { values.removeValue(forKey: key) }
    }

    public func isInherited(_ key: String) -> Bool { inheritance.isInherited(key) }

    public func setInherit(_ key: String, _ on: Bool) { inheritance.set(key, on) }

    public func setInheritAll(_ on: Bool) { inheritance.setAll(on) }

    /// Valor efectivo: resuelve la herencia recursivamente desde las carpetas padre; si se hereda de la raíz
    /// (o no hay valor) devuelve el valor por defecto de mRemoteNG.
    public func value(_ key: String) -> String {
        if isInherited(key), let p = parent {
            if p.kind == .root { return PropertySchema.byKey[key]?.defaultValue ?? "" }
            return p.value(key)
        }
        if let v = values[key] { return v }
        return PropertySchema.byKey[key]?.defaultValue ?? ""
    }

    public func bool(_ key: String) -> Bool {
        ["true", "1", "yes"].contains(value(key).lowercased())
    }

    /// Origen del valor efectivo (para el Config Grid).
    public func inheritanceSource(_ key: String) -> ConnectionNode? {
        guard isInherited(key), let p = parent, p.kind != .root else { return nil }
        return p.isInherited(key) ? (p.inheritanceSource(key) ?? p) : p
    }

    // MARK: - Accesores tipados

    public var protocolType: ConnectionProtocol { ConnectionProtocol.parse(value("Protocol")) ?? .rdp }
    public var hostname: String { value("Hostname") }
    public var username: String { value("Username") }
    public var password: String { value("Password") }
    public var domain: String { value("Domain") }
    public var panel: String { let p = value("Panel"); return p.isEmpty ? "General" : p }
    public var descriptionText: String { value("Description") }

    /// Puerto efectivo (si está vacío o 0 usa el del protocolo).
    public var port: Int {
        if let p = Int(value("Port").trimmingCharacters(in: .whitespaces)), p > 0 { return p }
        return protocolType.defaultPort
    }

    public var isContainer: Bool { kind != .connection }

    /// Ruta de nombres desde la raíz (excluida).
    public var path: [String] {
        var out: [String] = []
        var n: ConnectionNode? = self
        while let c = n, c.kind != .root { out.insert(c.name, at: 0); n = c.parent }
        return out
    }

    public func isDescendant(of other: ConnectionNode) -> Bool {
        var p = parent
        while let x = p { if x === other { return true }; p = x.parent }
        return false
    }

    // MARK: - Hijos

    public func addChild(_ node: ConnectionNode, at index: Int? = nil) {
        node.removeFromParent()
        node.parent = self
        if let i = index, i >= 0, i <= children.count { children.insert(node, at: i) } else { children.append(node) }
    }

    public func removeFromParent() {
        guard let p = parent else { return }
        p.children.removeAll { $0 === self }
        parent = nil
    }

    /// Recorrido en profundidad (sin incluir `self`).
    public var descendants: [ConnectionNode] {
        children.flatMap { [$0] + $0.descendants }
    }

    /// Copia profunda con nuevos Id.
    public func deepCopy() -> ConnectionNode {
        let n = ConnectionNode(kind: kind, id: UUID().uuidString.lowercased(), expanded: expanded)
        n.values = values
        n.inheritance = inheritance
        n.extraAttributes = extraAttributes
        for c in children { n.addChild(c.deepCopy()) }
        return n
    }
}
