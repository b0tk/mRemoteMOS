import Foundation

/// Importación/exportación CSV (separador `;`, como el exportador CSV de mRemoteNG).
public enum CSVConnections {
    static let fixed = ["Name", "Folder", "NodeType", "Id"]

    public static func export(_ tree: ConnectionTree, includePasswords: Bool) -> String {
        let props = PropertySchema.all.filter { $0.key != "Name" }
        let header = fixed + props.map(\.xmlName) + PropertySchema.inheritable.compactMap(\.inheritXml)
        var lines = [header.map(field).joined(separator: ";")]
        for n in tree.allNodes {
            var row = [n.name, n.path.dropLast().joined(separator: "/"), n.kind == .container ? "Container" : "Connection", n.id]
            for d in props {
                let v = n.rawValue(d.key) ?? d.defaultValue
                row.append(d.isEncrypted && !includePasswords ? "" : v)
            }
            for d in PropertySchema.inheritable { row.append(n.isInherited(d.key) ? "true" : "false") }
            lines.append(row.map(field).joined(separator: ";"))
        }
        return lines.joined(separator: "\r\n") + "\r\n"
    }

    static func field(_ s: String) -> String {
        if s.contains(";") || s.contains("\"") || s.contains("\n") || s.contains("\r") {
            return "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return s
    }

    static func rows(_ text: String, sep: Character) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var cur = ""
        var inQ = false
        var it = Array(text)
        var i = 0
        while i < it.count {
            let c = it[i]
            if inQ {
                if c == "\"" {
                    if i + 1 < it.count, it[i + 1] == "\"" { cur.append("\""); i += 1 } else { inQ = false }
                } else { cur.append(c) }
            } else if c == "\"" { inQ = true }
            else if c == sep { row.append(cur); cur = "" }
            else if c.isNewline {
                row.append(cur); cur = ""
                if !(row.count == 1 && row[0].isEmpty) { rows.append(row) }
                row = []
            } else { cur.append(c) }
            i += 1
        }
        if !cur.isEmpty || !row.isEmpty { row.append(cur); rows.append(row) }
        it.removeAll()
        return rows
    }

    public static func `import`(_ text: String) throws -> ConnectionTree {
        let firstLine = text.prefix { !$0.isNewline }
        let sep: Character = firstLine.contains(";") ? ";" : ","
        let all = rows(text, sep: sep)
        guard let header = all.first else { return ConnectionTree() }
        let cols = header.map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        let tree = ConnectionTree()
        var folders: [String: ConnectionNode] = ["": tree.root]

        func folder(_ path: String) -> ConnectionNode {
            if let f = folders[path] { return f }
            let comps = path.split(separator: "/").map(String.init)
            let parent = folder(comps.dropLast().joined(separator: "/"))
            let f = ConnectionNode(kind: .container, name: comps.last ?? path)
            parent.addChild(f)
            folders[path] = f
            return f
        }

        for r in all.dropFirst() {
            var dict: [String: String] = [:]
            for (i, c) in cols.enumerated() where i < r.count { dict[c] = r[i] }
            let name = dict["name"] ?? ""
            let path = dict["folder"] ?? dict["parent"] ?? ""
            let isContainer = (dict["nodetype"] ?? "").caseInsensitiveCompare("Container") == .orderedSame
            let full = path.isEmpty ? name : "\(path)/\(name)"
            let node: ConnectionNode
            if isContainer {
                node = folder(full)
            } else {
                node = ConnectionNode(kind: .connection, name: name)
                folder(path).addChild(node)
            }
            if let id = dict["id"], !id.isEmpty { node.id = id }
            for (k, v) in dict {
                if let d = PropertySchema.byXml[k], d.key != "Name" { node.setValue(d.key, v) }
                else if let d = PropertySchema.byInheritXml[k] { node.setInherit(d.key, ConfConsParser.parseBool(v)) }
            }
        }
        return tree
    }
}

/// Importa hosts de `~/.ssh/config` como conexiones SSH2.
public enum SSHConfigImporter {
    public static func parse(_ text: String) -> [ConnectionNode] {
        var result: [ConnectionNode] = []
        var current: [ConnectionNode] = []
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            let parts = line.split(maxSplits: 1, whereSeparator: { $0 == " " || $0 == "\t" || $0 == "=" })
            guard parts.count == 2 else { continue }
            let key = parts[0].lowercased()
            let val = parts[1].trimmingCharacters(in: .whitespaces)
            switch key {
            case "host":
                current = val.split(separator: " ").map(String.init)
                    .filter { !$0.contains("*") && !$0.contains("?") && !$0.hasPrefix("!") }
                    .map { alias in
                        let n = ConnectionNode(kind: .connection, name: alias)
                        n.setValue("Protocol", "SSH2"); n.setValue("Hostname", alias); n.setValue("Port", "22")
                        return n
                    }
                result += current
            case "match": current = []
            case "hostname": current.forEach { $0.setValue("Hostname", val) }
            case "user": current.forEach { $0.setValue("Username", val) }
            case "port": current.forEach { $0.setValue("Port", val) }
            default: break
            }
        }
        return result
    }
}
