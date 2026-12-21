import Foundation

/// Protocolos soportados (nombres idénticos a `ProtocolType` de mRemoteNG + `Serial` nativo de macOS).
public enum ConnectionProtocol: String, CaseIterable, Identifiable, Sendable {
    case rdp = "RDP", vnc = "VNC", ssh1 = "SSH1", ssh2 = "SSH2", telnet = "Telnet", rlogin = "Rlogin"
    case raw = "RAW", http = "HTTP", https = "HTTPS", ica = "ICA", intApp = "IntApp", powerShell = "PowerShell"
    case serial = "Serial"

    public var id: String { rawValue }

    public var defaultPort: Int {
        switch self {
        case .rdp: return 3389
        case .vnc: return 5900
        case .ssh1, .ssh2: return 22
        case .telnet, .raw: return 23
        case .rlogin: return 513
        case .http: return 80
        case .https: return 443
        case .ica: return 1494
        case .intApp, .powerShell: return 0
        case .serial: return 9600 // baudios
        }
    }

    public var isTerminal: Bool { [.ssh1, .ssh2, .telnet, .rlogin, .raw, .serial, .powerShell].contains(self) }

    public var displayName: String {
        switch self {
        case .intApp: return "Ext. App"
        case .serial: return "Serial (consola)"
        default: return rawValue
        }
    }

    /// Lectura tolerante (mayúsculas/minúsculas).
    public static func parse(_ s: String) -> ConnectionProtocol? {
        allCases.first { $0.rawValue.caseInsensitiveCompare(s.trimmingCharacters(in: .whitespaces)) == .orderedSame }
    }
}

public enum PropertyCategory: String, CaseIterable, Sendable {
    case display = "1. Display"
    case connection = "2. Connection"
    case protocolCat = "3. Protocol"
    case gateway = "4. RD Gateway"
    case appearance = "5. Appearance"
    case redirect = "6. Redirect"
    case misc = "7. Miscellaneous"
    case vnc = "8. VNC"
    case macOS = "9. macOS / Cisco"
}

public enum PropertyKind: Sendable, Equatable {
    case string, multiline, password, bool, int
    case choice([String])
}

/// Descriptor de una propiedad de `ConnectionInfo` (atributo XML de `confCons.xml`).
public struct PropertyDescriptor: Sendable, Identifiable {
    public let key: String          // nombre lógico (y de atributo salvo `xmlName`)
    public let xmlName: String      // atributo en confCons.xml
    public let inheritXml: String?  // atributo Inherit* (nil = no heredable)
    public let displayName: String
    public let category: PropertyCategory
    public let kind: PropertyKind
    public let defaultValue: String
    public let protocols: Set<ConnectionProtocol>? // nil = aplica a todos
    public let help: String

    public var id: String { key }
    public var inheritable: Bool { inheritXml != nil }
    public var isEncrypted: Bool { kind == .password }

    init(_ key: String, xml: String? = nil, inherit: Bool = true, inheritName: String? = nil, _ display: String,
         _ cat: PropertyCategory, _ kind: PropertyKind = .string, def: String = "",
         protocols: Set<ConnectionProtocol>? = nil, help: String = "") {
        self.key = key
        self.xmlName = xml ?? key
        self.inheritXml = inherit ? (inheritName ?? "Inherit\(key)") : nil
        self.displayName = display
        self.category = cat
        self.kind = kind
        self.defaultValue = def
        self.protocols = protocols
        self.help = help
    }

    public func applies(to p: ConnectionProtocol) -> Bool { protocols?.contains(p) ?? true }
}

public enum PropertySchema {
    static let rdp: Set<ConnectionProtocol> = [.rdp]
    static let rdpIca: Set<ConnectionProtocol> = [.rdp, .ica]
    static let putty: Set<ConnectionProtocol> = [.ssh1, .ssh2, .telnet, .rlogin, .raw, .serial]
    static let ssh: Set<ConnectionProtocol> = [.ssh1, .ssh2]
    static let vnc: Set<ConnectionProtocol> = [.vnc]
    static let web: Set<ConnectionProtocol> = [.http, .https]
    static let onOff = PropertyKind.bool

    public static let resolutions = ["FitToWindow", "Fullscreen", "SmartSize", "Res800x600", "Res1024x768", "Res1152x864",
        "Res1280x800", "Res1280x1024", "Res1366x768", "Res1440x900", "Res1600x900", "Res1600x1200", "Res1680x1050",
        "Res1920x1080", "Res1920x1200", "Res2048x1536", "Res2560x1440", "Res2560x1600", "Res2560x2048", "Res3840x2160"]

    /// Todas las propiedades, en el orden en que mRemoteNG las serializa/agrupa.
    public static let all: [PropertyDescriptor] = [
        // Display
        .init("Name", inherit: false, "Name", .display, help: "Nombre de la conexión."),
        .init("Description", xml: "Descr", "Description", .display, .multiline),
        .init("Icon", "Icon", .display, .choice(["mRemoteNG", "Switch", "Router", "Firewall", "Server", "Linux", "Windows", "Apple", "Database", "Printer", "WiFi", "Terminal", "Web"]), def: "mRemoteNG"),
        .init("Panel", "Panel", .display, def: "General"),
        .init("Color", "Color", .display),
        .init("TabColor", "Tab Color", .display),
        // Connection
        .init("Hostname", inherit: false, "Hostname/IP", .connection, help: "Host, IP, URL o dispositivo serie (/dev/cu.*)."),
        .init("Username", "Username", .connection),
        .init("Password", "Password", .connection, .password),
        .init("Domain", "Domain", .connection, protocols: [.rdp, .ica, .intApp, .powerShell]),
        .init("VmId", "VM Id", .connection, protocols: rdp),
        .init("ExternalCredentialProvider", "External Credential Provider", .connection, .choice(["None", "DelineaSecretServer", "ClickstudiosPasswordState"]), def: "None"),
        .init("UserViaAPI", "User via API", .connection),
        // Protocol
        .init("Protocol", "Protocol", .protocolCat, .choice(ConnectionProtocol.allCases.map(\.rawValue)), def: "RDP"),
        .init("RdpVersion", "RDP Version", .protocolCat, .choice(["Rdc6", "Rdc7", "Rdc8", "Rdc9", "Rdc10", "Rdc11", "Highest"]), def: "Highest", protocols: rdp),
        .init("ExtApp", "External Tool", .protocolCat, protocols: [.intApp]),
        .init("Port", "Port", .protocolCat, .int, def: "", help: "Vacío = puerto por defecto del protocolo. En Serial: baudios."),
        .init("SSHOptions", "SSH Options", .protocolCat, protocols: putty, help: "Argumentos extra para ssh (p.ej. -o KexAlgorithms=+...)."),
        .init("SSHTunnelConnectionName", "SSH Tunnel", .protocolCat),
        .init("OpeningCommand", "Opening Command", .protocolCat, protocols: putty, help: "Comando(s) enviados al conectar (separados por \\n)."),
        .init("PuttySession", "PuTTY Session", .protocolCat, def: "Default Settings", protocols: putty),
        .init("ICAEncryptionStrength", inheritName: "InheritICAEncryptionStrength", "Encryption Strength", .protocolCat, .choice(["EncrBasic", "Encr128BitLogonOnly", "Encr40Bit", "Encr56Bit", "Encr128Bit"]), def: "EncrBasic", protocols: [.ica]),
        .init("UseConsoleSession", xml: "ConnectToConsole", "Use Console Session", .protocolCat, onOff, def: "false", protocols: rdp),
        .init("RDPAuthenticationLevel", "Server Authentication", .protocolCat, .choice(["NoAuth", "AuthRequired", "WarnOnFailedAuth"]), def: "NoAuth", protocols: rdp),
        .init("RDPMinutesToIdleTimeout", "Minutes to Idle", .protocolCat, .int, def: "0", protocols: rdp),
        .init("RDPAlertIdleTimeout", "Alert on Idle disconnect", .protocolCat, onOff, def: "false", protocols: rdp),
        .init("LoadBalanceInfo", "Load Balance Info", .protocolCat, protocols: rdp),
        .init("RenderingEngine", "Rendering Engine", .protocolCat, .choice(["IE", "EdgeChromium", "Gecko"]), def: "IE", protocols: web),
        .init("UseCredSsp", "Use CredSSP", .protocolCat, onOff, def: "true", protocols: rdp),
        .init("UseRestrictedAdmin", "Use Restricted Admin", .protocolCat, onOff, def: "false", protocols: rdp),
        .init("UseRCG", "Use Remote Credential Guard", .protocolCat, onOff, def: "false", protocols: rdp),
        .init("UseVmId", "Use VM Id", .protocolCat, onOff, def: "false", protocols: rdp),
        .init("UseEnhancedMode", "Use Enhanced Mode", .protocolCat, onOff, def: "false", protocols: rdp),
        .init("RDPStartProgram", xml: "StartProgram", "Start Program", .protocolCat, protocols: rdp),
        .init("RDPStartProgramWorkDir", xml: "StartProgramWorkDir", "Start Program Work Dir", .protocolCat, protocols: rdp),
        // RD Gateway
        .init("RDGatewayUsageMethod", "Use Gateway", .gateway, .choice(["Never", "Always", "Detect"]), def: "Never", protocols: rdp),
        .init("RDGatewayHostname", "Gateway Hostname", .gateway, protocols: rdp),
        .init("RDGatewayUseConnectionCredentials", "Gateway Credentials", .gateway, .choice(["No", "Yes", "SmartCard", "ExternalCredentialProvider"]), def: "Yes", protocols: rdp),
        .init("RDGatewayUsername", "Gateway Username", .gateway, protocols: rdp),
        .init("RDGatewayPassword", "Gateway Password", .gateway, .password, protocols: rdp),
        .init("RDGatewayDomain", "Gateway Domain", .gateway, protocols: rdp),
        // Appearance
        .init("Resolution", "Resolution", .appearance, .choice(resolutions), def: "FitToWindow", protocols: rdpIca),
        .init("AutomaticResize", "Automatic Resize", .appearance, onOff, def: "true", protocols: rdp),
        .init("Colors", "Colors", .appearance, .choice(["Colors256", "Colors15Bit", "Colors16Bit", "Colors24Bit", "Colors32Bit"]), def: "Colors16Bit", protocols: rdpIca),
        .init("CacheBitmaps", "Cache Bitmaps", .appearance, onOff, def: "false", protocols: rdpIca),
        .init("DisplayWallpaper", "Display Wallpaper", .appearance, onOff, def: "false", protocols: rdp),
        .init("DisplayThemes", "Display Themes", .appearance, onOff, def: "false", protocols: rdp),
        .init("EnableFontSmoothing", "Font Smoothing", .appearance, onOff, def: "false", protocols: rdp),
        .init("EnableDesktopComposition", "Desktop Composition", .appearance, onOff, def: "false", protocols: rdp),
        .init("DisableFullWindowDrag", "Disable Full Window Drag", .appearance, onOff, def: "false", protocols: rdp),
        .init("DisableMenuAnimations", "Disable Menu Animations", .appearance, onOff, def: "false", protocols: rdp),
        .init("DisableCursorShadow", "Disable Cursor Shadow", .appearance, onOff, def: "false", protocols: rdp),
        .init("DisableCursorBlinking", "Disable Cursor Blinking", .appearance, onOff, def: "false", protocols: rdp),
        // Redirect
        .init("RedirectKeys", "Key Combinations", .redirect, onOff, def: "false", protocols: rdp),
        .init("RedirectDiskDrives", "Disk Drives", .redirect, .choice(["false", "true", "None", "Local", "All", "Custom"]), def: "false", protocols: rdp),
        .init("RedirectDiskDrivesCustom", "Custom Disk Drives", .redirect, protocols: rdp),
        .init("RedirectPrinters", "Printers", .redirect, onOff, def: "false", protocols: rdp),
        .init("RedirectClipboard", "Clipboard", .redirect, onOff, def: "true", protocols: rdp),
        .init("RedirectPorts", "Ports", .redirect, onOff, def: "false", protocols: rdp),
        .init("RedirectSmartCards", "Smart Cards", .redirect, onOff, def: "false", protocols: rdp),
        .init("RedirectSound", "Sounds", .redirect, .choice(["DoNotPlay", "BringToThisComputer", "LeaveAtRemoteComputer"]), def: "DoNotPlay", protocols: rdp),
        .init("SoundQuality", "Sound Quality", .redirect, .choice(["Dynamic", "Medium", "High"]), def: "Dynamic", protocols: rdp),
        .init("RedirectAudioCapture", "Audio Capture", .redirect, onOff, def: "false", protocols: rdp),
        // Misc
        .init("PreExtApp", "External Tool Before", .misc),
        .init("PostExtApp", "External Tool After", .misc),
        .init("MacAddress", "MAC Address", .misc),
        .init("UserField", "User Field", .misc),
        .init("EnvironmentTags", "Environment Tags", .misc),
        .init("Favorite", "Favorite", .misc, onOff, def: "false"),
        // VNC
        .init("VNCCompression", "Compression", .vnc, .choice(["CompNone", "Comp0", "Comp1", "Comp2", "Comp3", "Comp4", "Comp5", "Comp6", "Comp7", "Comp8", "Comp9"]), def: "CompNone", protocols: vnc),
        .init("VNCEncoding", "Encoding", .vnc, .choice(["EncHextile", "EncRaw", "EncRRE", "EncCorre", "EncTight", "EncZlib", "EncZLibHex", "EncZRLE"]), def: "EncHextile", protocols: vnc),
        .init("VNCAuthMode", "Authentication Mode", .vnc, .choice(["AuthVNC", "AuthWin"]), def: "AuthVNC", protocols: vnc),
        .init("VNCProxyType", "Proxy Type", .vnc, .choice(["ProxyNone", "ProxyHTTP", "ProxySocks5", "ProxyUltra"]), def: "ProxyNone", protocols: vnc),
        .init("VNCProxyIP", "Proxy Address", .vnc, protocols: vnc),
        .init("VNCProxyPort", "Proxy Port", .vnc, .int, def: "0", protocols: vnc),
        .init("VNCProxyUsername", "Proxy Username", .vnc, protocols: vnc),
        .init("VNCProxyPassword", "Proxy Password", .vnc, .password, protocols: vnc),
        .init("VNCColors", "Colors", .vnc, .choice(["ColNormal", "Col8Bit"]), def: "ColNormal", protocols: vnc),
        .init("VNCSmartSizeMode", "Smart Size", .vnc, .choice(["SmartSNo", "SmartSFree", "SmartSAspect"]), def: "SmartSAspect", protocols: vnc),
        .init("VNCViewOnly", "View Only", .vnc, onOff, def: "false", protocols: vnc),
        // macOS / Cisco (atributos propios; mRemoteNG Windows los ignora)
        .init("NMCiscoLegacy", "Cisco Legacy Crypto", .macOS, onOff, def: "false", protocols: ssh,
              help: "Habilita KEX/HostKey/Ciphers antiguos (dh-group1/14-sha1, ssh-rsa, aes-cbc, 3des) para IOS antiguos."),
        .init("NMStrictHostKey", "Host Key Checking", .macOS, .choice(["accept-new", "ask", "no", "yes"]), def: "accept-new", protocols: ssh),
        .init("NMKeepAlive", "Keep-Alive (s)", .macOS, .int, def: "30", protocols: ssh),
        .init("NMAutoLogin", "Auto Login", .macOS, onOff, def: "true", protocols: putty, help: "Envía usuario/contraseña al detectar los prompts."),
        .init("NMSessionLog", "Session Log", .macOS, onOff, def: "false", protocols: putty),
        .init("NMIgnoreCertErrors", "Ignore Cert Errors", .macOS, onOff, def: "true", protocols: web),
        .init("NMBackspaceCtrlH", "Backspace sends ^H", .macOS, onOff, def: "false", protocols: putty),
    ]

    public static let byKey: [String: PropertyDescriptor] = Dictionary(uniqueKeysWithValues: all.map { ($0.key, $0) })
    public static let byXml: [String: PropertyDescriptor] = Dictionary(uniqueKeysWithValues: all.map { ($0.xmlName.lowercased(), $0) })
    public static let byInheritXml: [String: PropertyDescriptor] = Dictionary(uniqueKeysWithValues: all.compactMap { d in d.inheritXml.map { ($0.lowercased(), d) } })
    public static var inheritable: [PropertyDescriptor] { all.filter(\.inheritable) }

    /// Atributos estructurales del nodo (no son propiedades).
    public static let structural: Set<String> = ["name", "type", "expanded", "id"]
}
