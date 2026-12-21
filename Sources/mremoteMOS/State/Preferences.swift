import Foundation
import AppKit
import Security

/// Preferencias globales (Tools ▸ Options de mRemoteNG).
enum Pref {
    static let theme = "theme"                       // system | dark | light
    static let termFontName = "termFontName"
    static let termFontSize = "termFontSize"
    static let termScheme = "termScheme"             // putty | dark | light | solarized
    static let logDirectory = "logDirectory"
    static let sessionLogging = "sessionLogging"
    static let globalCiscoLegacy = "globalCiscoLegacy"
    static let sshPath = "sshPath"
    static let freerdpPath = "freerdpPath"
    static let pwshPath = "pwshPath"
    static let rdpClient = "rdpClient"               // auto | windowsapp | freerdp
    static let confirmCloseTab = "confirmCloseTab"
    static let closeTabOnDisconnect = "closeTabOnDisconnect"
    static let autoSave = "autoSave"
    static let lastFile = "lastFile"
    static let quickHistory = "quickHistory"
    static let storeMasterInKeychain = "storeMasterInKeychain"
    static let kdfIterations = "kdfIterations"
    static let fullFileEncryption = "fullFileEncryption"
    static let showAllProperties = "showAllProperties"
    static let openConnectionsOnStartup = "openConnectionsOnStartup"
    static let lastOpenIDs = "lastOpenIDs"

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            theme: "system", termFontName: "Menlo", termFontSize: 13.0, termScheme: "putty",
            logDirectory: AppPaths.logs.path, sessionLogging: false, globalCiscoLegacy: false,
            sshPath: "/usr/bin/ssh", freerdpPath: "", pwshPath: "", rdpClient: "auto",
            confirmCloseTab: true, closeTabOnDisconnect: false, autoSave: true,
            storeMasterInKeychain: false, kdfIterations: 10000, fullFileEncryption: false,
            showAllProperties: false, openConnectionsOnStartup: false,
        ])
    }

    static var d: UserDefaults { .standard }
    static func bool(_ k: String) -> Bool { d.bool(forKey: k) }
    static func string(_ k: String) -> String { d.string(forKey: k) ?? "" }
}

/// Migración desde NMRemote: copia la carpeta de datos y las preferencias al nuevo nombre (no borra nada antiguo).
enum LegacyMigration {
    static let oldDomain = "local.nmremote.app"
    static let newDomain = "local.mremotemos.app"
    static let oldFolder = "NMRemote"
    static let newFolder = "mremoteMOS"
    static var appSupportRoot: URL { FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0] }
    static var oldSupport: URL { appSupportRoot.appendingPathComponent(oldFolder, isDirectory: true) }
    static var newSupport: URL { appSupportRoot.appendingPathComponent(newFolder, isDirectory: true) }

    /// Traduce una ruta dentro de la carpeta antigua a la nueva.
    static func newPath(forOldPath p: String) -> String {
        let o = oldSupport.path, n = newSupport.path
        return p == o || p.hasPrefix(o + "/") ? n + p.dropFirst(o.count) : p
    }
    static func oldPath(forNewPath p: String) -> String? {
        let o = oldSupport.path, n = newSupport.path
        return p.hasPrefix(n + "/") ? o + p.dropFirst(n.count) : nil
    }

    static func run() {
        let fm = FileManager.default
        // 1) Carpeta de datos (confCons.xml, extApps.xml, Logs…): copia elemento a elemento lo que falte.
        if fm.fileExists(atPath: oldSupport.path) {
            try? fm.createDirectory(at: newSupport, withIntermediateDirectories: true)
            for item in (try? fm.contentsOfDirectory(atPath: oldSupport.path)) ?? [] {
                let dst = newSupport.appendingPathComponent(item)
                if !fm.fileExists(atPath: dst.path) { try? fm.copyItem(at: oldSupport.appendingPathComponent(item), to: dst) }
            }
        }
        // 2) Preferencias: una sola vez; copia las claves antiguas que el dominio nuevo aún no tenga.
        let d = UserDefaults.standard
        var cur = d.persistentDomain(forName: newDomain) ?? [:]
        if cur["migratedFromNMRemote"] == nil, let old = d.persistentDomain(forName: oldDomain), !old.isEmpty {
            for (k, v) in old where cur[k] == nil && !k.hasPrefix("NS") {
                if [Pref.lastFile, Pref.logDirectory].contains(k), let p = v as? String { cur[k] = newPath(forOldPath: p) } else { cur[k] = v }
            }
            cur["migratedFromNMRemote"] = true
            d.setPersistentDomain(cur, forName: newDomain)
        }
    }
}

enum AppPaths {
    static var support: URL {
        let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(LegacyMigration.newFolder, isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }
    static var defaultConfCons: URL { support.appendingPathComponent("confCons.xml") }
    static var extApps: URL { support.appendingPathComponent("extApps.xml") }
    static var logs: URL { support.appendingPathComponent("Logs", isDirectory: true) }
    static var temp: URL {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("mremoteMOS", isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        return u
    }

    static func findExecutable(_ names: [String]) -> String? {
        let dirs = ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin", "/usr/sbin", "/sbin"]
        for n in names {
            if n.hasPrefix("/"), FileManager.default.isExecutableFile(atPath: n) { return n }
            for d in dirs where FileManager.default.isExecutableFile(atPath: "\(d)/\(n)") { return "\(d)/\(n)" }
        }
        return nil
    }
}

/// Keychain (solo si el usuario lo habilita): guarda la contraseña maestra por archivo.
enum Keychain {
    static let service = "local.mremotemos.master-password"

    static func save(_ password: String, account: String) {
        delete(account: account)
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                kSecAttrAccount as String: account, kSecValueData as String: Data(password.utf8),
                                kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        SecItemAdd(q as CFDictionary, nil)
    }

    /// Servicio usado cuando la app se llamaba NMRemote (se lee como respaldo y se migra al nuevo).
    static let legacyService = "local.nmremote.master-password"

    static func load(account: String) -> String? {
        if let pw = load(account: account, service: service) { return pw }
        // Respaldo: contraseña guardada por NMRemote (misma ruta o la ruta equivalente en la carpeta antigua).
        let candidates = [account, LegacyMigration.oldPath(forNewPath: account)].compactMap { $0 }
        for a in candidates {
            if let pw = load(account: a, service: legacyService) { save(pw, account: account); return pw }
        }
        return nil
    }

    private static func load(account: String, service: String) -> String? {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
                                kSecAttrAccount as String: account, kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }

    static func delete(account: String) {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
        SecItemDelete(q as CFDictionary)
    }
}

/// Esquemas de color de terminal.
struct TerminalScheme {
    let background: NSColor
    let foreground: NSColor
    let caret: NSColor

    static func named(_ n: String) -> TerminalScheme {
        switch n {
        case "light": return .init(background: .white, foreground: .black, caret: .darkGray)
        case "solarized": return .init(background: NSColor(srgbRed: 0, green: 0.169, blue: 0.212, alpha: 1),
                                       foreground: NSColor(srgbRed: 0.514, green: 0.58, blue: 0.588, alpha: 1), caret: .systemYellow)
        case "dark": return .init(background: NSColor(white: 0.11, alpha: 1), foreground: NSColor(white: 0.9, alpha: 1), caret: .systemGreen)
        default: return .init(background: .black, foreground: NSColor(white: 0.75, alpha: 1), caret: NSColor(white: 0.75, alpha: 1)) // PuTTY
        }
    }

    static var current: TerminalScheme { named(Pref.string(Pref.termScheme)) }

    static var font: NSFont {
        let size = CGFloat(Pref.d.double(forKey: Pref.termFontSize))
        return NSFont(name: Pref.string(Pref.termFontName), size: size > 0 ? size : 13)
            ?? NSFont.monospacedSystemFont(ofSize: size > 0 ? size : 13, weight: .regular)
    }
}
