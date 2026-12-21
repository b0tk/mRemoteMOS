import SwiftUI
import AppKit
import MremoteMOSCore

/// Tools ▸ Options.
struct PreferencesView: View {
    var body: some View {
        TabView {
            GeneralPrefs().tabItem { Label("General", systemImage: "gearshape") }
            AppearancePrefs().tabItem { Label("Apariencia", systemImage: "paintbrush") }
            ConnectionsPrefs().tabItem { Label("Conexiones", systemImage: "network") }
            SecurityPrefs().tabItem { Label("Seguridad", systemImage: "lock") }
            AdvancedPrefs().tabItem { Label("Avanzado", systemImage: "wrench.and.screwdriver") }
        }
        .frame(width: 560, height: 380)
        .environmentObject(AppStore.shared)
    }
}

struct GeneralPrefs: View {
    @AppStorage(Pref.autoSave) var autoSave = true
    @AppStorage(Pref.openConnectionsOnStartup) var reopen = false
    @AppStorage(Pref.confirmCloseTab) var confirmClose = true
    @AppStorage(Pref.closeTabOnDisconnect) var closeOnDisc = false
    @EnvironmentObject var store: AppStore
    var body: some View {
        Form {
            Toggle("Guardar automáticamente los cambios en el archivo de conexiones", isOn: $autoSave)
            Toggle("Reabrir las conexiones de la última sesión al iniciar", isOn: $reopen)
            Toggle("Confirmar al cerrar pestañas conectadas", isOn: $confirmClose)
            Toggle("Cerrar la pestaña al desconectarse", isOn: $closeOnDisc)
            LabeledContent("Archivo actual") { Text(store.fileURL.path).textSelection(.enabled).font(.caption) }
            Button("Mostrar en Finder") { NSWorkspace.shared.activateFileViewerSelecting([store.fileURL]) }
        }
        .padding()
    }
}

struct AppearancePrefs: View {
    @AppStorage(Pref.theme) var theme = "system"
    @AppStorage(Pref.termFontName) var fontName = "Menlo"
    @AppStorage(Pref.termFontSize) var fontSize = 13.0
    @AppStorage(Pref.termScheme) var scheme = "putty"
    @EnvironmentObject var store: AppStore
    var body: some View {
        Form {
            Picker("Tema", selection: $theme) {
                Text("Sistema").tag("system"); Text("Oscuro").tag("dark"); Text("Claro").tag("light")
            }
            Picker("Fuente del terminal", selection: $fontName) {
                ForEach(["Menlo", "Monaco", "SF Mono", "Courier New", "Andale Mono", "JetBrains Mono", "Fira Code"], id: \.self) { Text($0).tag($0) }
            }
            Stepper("Tamaño: \(Int(fontSize)) pt", value: $fontSize, in: 8...32)
            Picker("Colores del terminal", selection: $scheme) {
                Text("PuTTY (negro)").tag("putty"); Text("Oscuro").tag("dark"); Text("Claro").tag("light"); Text("Solarized").tag("solarized")
            }
        }
        .padding()
        .onChange(of: theme) { _, t in Appearance.apply(t) }
        .onChange(of: fontName) { _, _ in store.applyTerminalPreferences() }
        .onChange(of: fontSize) { _, _ in store.applyTerminalPreferences() }
        .onChange(of: scheme) { _, _ in store.applyTerminalPreferences() }
    }
}

enum Appearance {
    static func apply(_ t: String) {
        NSApp.appearance = t == "dark" ? NSAppearance(named: .darkAqua) : t == "light" ? NSAppearance(named: .aqua) : nil
    }
}

struct ConnectionsPrefs: View {
    @AppStorage(Pref.globalCiscoLegacy) var legacy = false
    @AppStorage(Pref.sessionLogging) var logging = false
    @AppStorage(Pref.logDirectory) var logDir = AppPaths.logs.path
    var body: some View {
        Form {
            Toggle("Perfil Cisco Legacy para TODAS las conexiones SSH", isOn: $legacy)
            Text("Habilita diffie-hellman-group1/14-sha1, ssh-rsa, aes-cbc/3des-cbc y hmac-sha1 (solo los soportados por el ssh local). También se puede activar por conexión o carpeta (propiedad \"Cisco Legacy Crypto\", heredable).")
                .font(.caption).foregroundStyle(.secondary)
            Toggle("Guardar log de todas las sesiones de terminal", isOn: $logging)
            HStack {
                TextField("Carpeta de logs", text: $logDir)
                Button("Elegir…") {
                    let p = NSOpenPanel(); p.canChooseDirectories = true; p.canChooseFiles = false
                    if p.runModal() == .OK, let u = p.url { logDir = u.path }
                }
                Button("Abrir") { NSWorkspace.shared.open(URL(fileURLWithPath: logDir)) }
            }
        }
        .padding()
    }
}

struct SecurityPrefs: View {
    @EnvironmentObject var store: AppStore
    @AppStorage(Pref.storeMasterInKeychain) var keychain = false
    @AppStorage(Pref.kdfIterations) var iterations = 10000
    @State private var newPw = ""
    @State private var confirm = ""
    var body: some View {
        Form {
            LabeledContent("Estado") { Text(store.isProtected ? "Protegido con contraseña maestra" : "Clave por defecto de mRemoteNG") }
            SecureField("Nueva contraseña maestra", text: $newPw)
            SecureField("Confirmar", text: $confirm)
            HStack {
                Button("Establecer / cambiar") { store.setMasterPassword(newPw); newPw = ""; confirm = "" }
                    .disabled(newPw.isEmpty || newPw != confirm)
                Button("Quitar contraseña maestra") { store.setMasterPassword(nil) }.disabled(!store.isProtected)
            }
            Toggle("Guardar la contraseña maestra en el Llavero de macOS", isOn: $keychain)
                .onChange(of: keychain) { _, on in if !on { Keychain.delete(account: store.fileURL.path) } }
            Stepper("Iteraciones PBKDF2: \(iterations)", value: $iterations, in: 1000...100000, step: 1000)
            Toggle("Cifrar el archivo completo (FullFileEncryption)", isOn: Binding(get: { store.docInfo.fullFileEncryption }, set: { store.setFullFileEncryption($0) }))
        }
        .padding()
    }
}

struct AdvancedPrefs: View {
    @AppStorage(Pref.sshPath) var ssh = "/usr/bin/ssh"
    @AppStorage(Pref.freerdpPath) var freerdp = ""
    @AppStorage(Pref.pwshPath) var pwsh = ""
    @AppStorage(Pref.rdpClient) var rdpClient = "auto"
    var body: some View {
        Form {
            TextField("Ruta de ssh", text: $ssh)
            Picker("Cliente RDP", selection: $rdpClient) {
                Text("Automático (FreeRDP si existe, si no Windows App)").tag("auto")
                Text("Windows App").tag("windowsapp")
                Text("FreeRDP").tag("freerdp")
            }
            TextField("Ruta de xfreerdp3 (opcional)", text: $freerdp)
            TextField("Ruta de pwsh (opcional)", text: $pwsh)
            LabeledContent("ssh detectado") {
                Text(SSHCapabilities.detect(sshPath: ssh).kex.isEmpty ? "No disponible" : "OK (\(SSHCapabilities.detect(sshPath: ssh).kex.count) KEX)").font(.caption)
            }
        }
        .padding()
    }
}
