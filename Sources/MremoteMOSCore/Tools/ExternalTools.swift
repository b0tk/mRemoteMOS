import Foundation

/// Herramienta externa (equivalente a `ExternalTool` de mRemoteNG / extApps.xml).
public struct ExternalTool: Identifiable, Equatable, Sendable {
    public var id = UUID()
    public var displayName: String
    public var fileName: String
    public var arguments: String
    public var workingDir: String
    public var waitForExit: Bool
    public var tryIntegrate: Bool
    public var runElevated: Bool
    public var showOnToolbar: Bool
    public var category: String
    public var iconFilePath: String

    public init(displayName: String, fileName: String, arguments: String = "", workingDir: String = "", waitForExit: Bool = false,
                tryIntegrate: Bool = false, runElevated: Bool = false, showOnToolbar: Bool = true, category: String = "", iconFilePath: String = "") {
        self.displayName = displayName; self.fileName = fileName; self.arguments = arguments; self.workingDir = workingDir
        self.waitForExit = waitForExit; self.tryIntegrate = tryIntegrate; self.runElevated = runElevated
        self.showOnToolbar = showOnToolbar; self.category = category; self.iconFilePath = iconFilePath
    }

    public static func == (a: ExternalTool, b: ExternalTool) -> Bool {
        a.displayName == b.displayName && a.fileName == b.fileName && a.arguments == b.arguments && a.workingDir == b.workingDir &&
        a.waitForExit == b.waitForExit && a.tryIntegrate == b.tryIntegrate && a.runElevated == b.runElevated &&
        a.showOnToolbar == b.showOnToolbar && a.category == b.category && a.iconFilePath == b.iconFilePath
    }

    /// Herramientas por defecto útiles en macOS para redes Cisco.
    public static let defaults: [ExternalTool] = [
        ExternalTool(displayName: "Ping", fileName: "/sbin/ping", arguments: "-c 4 %HOSTNAME%", waitForExit: true, tryIntegrate: true),
        ExternalTool(displayName: "Traceroute", fileName: "/usr/sbin/traceroute", arguments: "%HOSTNAME%", waitForExit: true, tryIntegrate: true),
        ExternalTool(displayName: "Port Check (nc)", fileName: "/usr/bin/nc", arguments: "-vz -G 3 %HOSTNAME% %PORT%", waitForExit: true, tryIntegrate: true),
        ExternalTool(displayName: "SSH en Terminal.app", fileName: "/usr/bin/open", arguments: "-a Terminal ssh://%USERNAME%@%HOSTNAME%:%PORT%", showOnToolbar: false),
    ]
}

/// Persistencia de extApps.xml (mismo formato que mRemoteNG).
public enum ExternalToolsStore {
    public static func parse(_ data: Data) throws -> [ExternalTool] {
        let doc = try XMLDocument(data: data, options: [])
        guard let root = doc.rootElement() else { return [] }
        return root.elements(forName: "App").map { el in
            let a = ConfConsParser.attributes(of: el)
            func b(_ k: String) -> Bool { ConfConsParser.parseBool(a[k.lowercased()]) }
            return ExternalTool(displayName: a["displayname"] ?? "", fileName: a["filename"] ?? "", arguments: a["arguments"] ?? "",
                                workingDir: a["workingdir"] ?? "", waitForExit: b("WaitForExit"), tryIntegrate: b("TryToIntegrate"),
                                runElevated: b("RunElevated"), showOnToolbar: a["showontoolbar"] == nil ? true : b("ShowOnToolbar"),
                                category: a["category"] ?? "", iconFilePath: a["iconfilepath"] ?? "")
        }
    }

    public static func serialize(_ tools: [ExternalTool]) -> Data {
        let e = ConfConsSerializer.esc
        var s = "<?xml version=\"1.0\" encoding=\"utf-8\"?>\n<Apps>\n"
        for t in tools {
            s += "  <App DisplayName=\"\(e(t.displayName))\" FileName=\"\(e(t.fileName))\" Arguments=\"\(e(t.arguments))\" WorkingDir=\"\(e(t.workingDir))\" "
            s += "WaitForExit=\"\(t.waitForExit)\" TryToIntegrate=\"\(t.tryIntegrate)\" RunElevated=\"\(t.runElevated)\" ShowOnToolbar=\"\(t.showOnToolbar)\" "
            s += "Category=\"\(e(t.category))\" IconFilePath=\"\(e(t.iconFilePath))\" />\n"
        }
        s += "</Apps>\n"
        return Data(s.utf8)
    }
}

/// Sustitución de variables de External Tools (`ExternalToolArgumentParser` de mRemoteNG).
/// `%VAR%` → escapado para shell (comillas simples si hace falta), `%-VAR%` → escapado dentro de comillas dobles,
/// `%!VAR%` → sin escapar. Variables desconocidas → variables de entorno o se dejan literales.
public struct ExternalToolArgumentParser {
    public let node: ConnectionNode?
    public let environment: [String: String]

    public init(node: ConnectionNode?, environment: [String: String] = ProcessInfo.processInfo.environment) {
        self.node = node; self.environment = environment
    }

    func variable(_ name: String) -> String? {
        guard let n = node else { return nil }
        switch name.uppercased() {
        case "NAME", "CONNECTIONNAME": return n.name
        case "HOSTNAME": return n.hostname
        case "PORT": return String(n.port)
        case "USERNAME": return n.username
        case "PASSWORD": return n.password
        case "DOMAIN": return n.domain
        case "DESCRIPTION": return n.descriptionText
        case "MACADDRESS": return n.value("MacAddress")
        case "USERFIELD": return n.value("UserField")
        case "PROTOCOL": return n.protocolType.rawValue
        case "PANEL": return n.panel
        case "SSHOPTIONS": return n.value("SSHOptions")
        case "PUTTYSESSION": return n.value("PuttySession")
        case "ENVIRONMENTTAGS": return n.value("EnvironmentTags")
        default: return nil
        }
    }

    public func parse(_ input: String) -> String {
        let chars = Array(input)
        var out = ""
        var i = 0
        while i < chars.count {
            let c = chars[i]
            guard c == "%", let close = chars[(i + 1)...].firstIndex(of: "%") else { out.append(c); i += 1; continue }
            var token = String(chars[(i + 1)..<close])
            var mode: Character = " "
            if let f = token.first, f == "-" || f == "!" { mode = f; token.removeFirst() }
            let validName = !token.isEmpty && token.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" }
            if validName, let v = variable(token) {
                switch mode {
                case "!": out += v
                case "-": out += v.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
                        .replacingOccurrences(of: "$", with: "\\$").replacingOccurrences(of: "`", with: "\\`")
                default: out += ShellWords.quote(v)
                }
                i = close + 1
            } else if validName, mode == " ", let env = environment[token] {
                out += env
                i = close + 1
            } else {
                out.append("%")
                i += 1
            }
        }
        return out
    }
}
