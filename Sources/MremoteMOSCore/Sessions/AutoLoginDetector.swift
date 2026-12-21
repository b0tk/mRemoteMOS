import Foundation

/// Detecta prompts de login (Cisco "Username:/Password:", ssh "user@host's password:") y prompts de CLI
/// para enviar credenciales una sola vez y luego los comandos de apertura (OpeningCommand / Post-Connect).
public struct AutoLoginDetector {
    public let username: String
    public let password: String
    public let openingCommands: [String]
    public private(set) var usernameSent = false
    public private(set) var passwordSent = false
    public private(set) var commandsSent = false
    private var buffer = ""

    static let ansi = try! NSRegularExpression(pattern: "\u{1B}(\\[[0-9;?]*[ -/]*[@-~]|\\][^\u{07}\u{1B}]*(\u{07}|\u{1B}\\\\)|[()][A-Za-z0-9]|[=>78DEHMc])")
    static let userPrompt = try! NSRegularExpression(pattern: "(?i)(user ?name|login|user)\\s*:\\s*$")
    static let passPrompt = try! NSRegularExpression(pattern: "(?i)(password|passcode|contraseña)[^\\n:]{0,20}:\\s*$")
    static let cliPrompt = try! NSRegularExpression(pattern: "^[^\\s:][^\\n]{0,100}[>#$%]\\s?$")

    public init(username: String, password: String, openingCommands: [String]) {
        self.username = username
        self.password = password
        self.openingCommands = openingCommands.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    public var isFinished: Bool {
        (passwordSent || password.isEmpty) && (commandsSent || openingCommands.isEmpty)
    }

    static func stripANSI(_ s: String) -> String {
        let r = NSRange(s.startIndex..., in: s)
        return ansi.stringByReplacingMatches(in: s, range: r, withTemplate: "")
    }

    static func matches(_ re: NSRegularExpression, _ s: String) -> Bool {
        re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil
    }

    /// Alimenta salida del terminal; devuelve los textos a enviar.
    public mutating func feed(_ chunk: String) -> [String] {
        if isFinished { return [] }
        buffer += Self.stripANSI(chunk)
        if buffer.count > 1024 { buffer = String(buffer.suffix(512)) }
        let lastLine = buffer.components(separatedBy: CharacterSet.newlines).last ?? ""

        if !passwordSent, !password.isEmpty, Self.matches(Self.passPrompt, lastLine) {
            passwordSent = true; buffer = ""
            return [password + "\r"]
        }
        if !usernameSent, !passwordSent, !username.isEmpty, Self.matches(Self.userPrompt, lastLine) {
            usernameSent = true; buffer = ""
            return [username + "\r"]
        }
        if !commandsSent, !openingCommands.isEmpty, Self.matches(Self.cliPrompt, lastLine),
           !Self.matches(Self.passPrompt, lastLine), !Self.matches(Self.userPrompt, lastLine) {
            commandsSent = true; buffer = ""
            return openingCommands.map { $0 + "\r" }
        }
        return []
    }
}
