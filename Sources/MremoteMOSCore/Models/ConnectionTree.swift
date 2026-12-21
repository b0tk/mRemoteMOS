import Foundation

public enum ConnectionTreeError: Error, LocalizedError {
    case cannotMoveIntoItself
    case targetNotContainer

    public var errorDescription: String? {
        switch self {
        case .cannotMoveIntoItself: return "No se puede mover una carpeta dentro de sí misma."
        case .targetNotContainer: return "El destino debe ser una carpeta."
        }
    }
}

/// Árbol jerárquico Root -> Container -> Connection.
public final class ConnectionTree {
    public let root: ConnectionNode

    public init(root: ConnectionNode? = nil) {
        self.root = root ?? ConnectionNode(kind: .root, name: "Connections", id: "root")
    }

    public var allNodes: [ConnectionNode] { root.descendants }
    public var allConnections: [ConnectionNode] { allNodes.filter { $0.kind == .connection } }
    public var allContainers: [ConnectionNode] { allNodes.filter { $0.kind == .container } }

    public func find(id: String) -> ConnectionNode? {
        if root.id == id { return root }
        return allNodes.first { $0.id == id }
    }

    public func find(name: String) -> ConnectionNode? {
        allNodes.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    /// Búsqueda por nombre, host, descripción o user field (como el filtro del panel Connections).
    public func filter(_ text: String) -> [ConnectionNode] {
        let q = text.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return allConnections }
        return allConnections.filter { n in
            [n.name, n.hostname, n.descriptionText, n.value("UserField"), n.value("EnvironmentTags")]
                .contains { $0.lowercased().contains(q) }
        }
    }

    public func move(_ node: ConnectionNode, into target: ConnectionNode, at index: Int? = nil) throws {
        guard target.isContainer else { throw ConnectionTreeError.targetNotContainer }
        if node === target || target.isDescendant(of: node) { throw ConnectionTreeError.cannotMoveIntoItself }
        var idx = index
        if let i = index, node.parent === target, let cur = target.children.firstIndex(where: { $0 === node }), cur < i {
            idx = i - 1
        }
        target.addChild(node, at: idx)
    }

    @discardableResult
    public func duplicate(_ node: ConnectionNode) -> ConnectionNode {
        let copy = node.deepCopy()
        let parent = node.parent ?? root
        let idx = (parent.children.firstIndex { $0 === node } ?? parent.children.count - 1) + 1
        parent.addChild(copy, at: idx)
        return copy
    }

    public func remove(_ node: ConnectionNode) {
        guard node !== root else { return }
        node.removeFromParent()
    }

    public func moveUp(_ node: ConnectionNode) {
        guard let p = node.parent, let i = p.children.firstIndex(where: { $0 === node }), i > 0 else { return }
        p.children.swapAt(i, i - 1)
    }

    public func moveDown(_ node: ConnectionNode) {
        guard let p = node.parent, let i = p.children.firstIndex(where: { $0 === node }), i < p.children.count - 1 else { return }
        p.children.swapAt(i, i + 1)
    }

    public func sort(_ container: ConnectionNode? = nil, ascending: Bool = true, recursive: Bool = true) {
        let c = container ?? root
        c.children.sort {
            let r = $0.name.localizedStandardCompare($1.name)
            return ascending ? r == .orderedAscending : r == .orderedDescending
        }
        if recursive { for ch in c.children where ch.isContainer { sort(ch, ascending: ascending, recursive: true) } }
    }
}
