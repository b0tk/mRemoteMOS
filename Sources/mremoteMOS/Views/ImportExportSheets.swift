import SwiftUI
import AppKit
import UniformTypeIdentifiers
import MremoteMOSCore

/// Diálogos de archivo (File ▸ Open / Import / Export).

enum FileActions {
    static func pick(_ types: [UTType], title: String) -> URL? {
        let p = NSOpenPanel()
        p.title = title
        p.allowedContentTypes = types
        p.allowsMultipleSelection = false
        p.canChooseDirectories = false
        return p.runModal() == .OK ? p.url : nil
    }

    static func importXML() {
        guard let u = pick([.xml], title: "Importar confCons.xml de mRemoteNG") else { return }
        let s = AppStore.shared
        s.importXML(url: u, into: s.selectedNode)
    }

    static func openFile() {
        guard let u = pick([.xml], title: "Abrir archivo de conexiones") else { return }
        AppStore.shared.open(url: u)
    }

    static func importCSV() {
        guard let u = pick([.commaSeparatedText, .plainText], title: "Importar CSV") else { return }
        AppStore.shared.importCSV(url: u)
    }

    static func newFile() {
        let p = NSSavePanel()
        p.title = "Nuevo archivo de conexiones"
        p.nameFieldStringValue = "confCons.xml"
        p.allowedContentTypes = [.xml]
        if p.runModal() == .OK, let u = p.url { AppStore.shared.newFile(at: u) }
    }

    static func saveAs() {
        let p = NSSavePanel()
        p.nameFieldStringValue = "confCons.xml"
        p.allowedContentTypes = [.xml]
        if p.runModal() == .OK, let u = p.url { AppStore.shared.saveAs(url: u) }
    }
}

/// Solicita la contraseña maestra cuando el nodo raíz tiene `Protected` con contraseña de usuario.
struct PasswordPromptSheet: View {
    @EnvironmentObject var store: AppStore
    let prompt: PasswordPrompt
    @State private var password = ""
    @State private var remember = Pref.bool(Pref.storeMasterInKeychain)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Contraseña maestra requerida", systemImage: "lock.fill").font(.headline)
            Text("\"\(prompt.fileName)\" está protegido con una contraseña maestra de mRemoteNG.").font(.callout)
            SecureField("Contraseña", text: $password).textFieldStyle(.roundedBorder).onSubmit(ok)
            if let e = prompt.error { Text(e).foregroundStyle(.red).font(.caption) }
            Toggle("Recordar en el Llavero (Keychain)", isOn: $remember)
            HStack {
                Spacer()
                Button("Cancelar") { store.cancelPassword() }.keyboardShortcut(.cancelAction)
                Button("Abrir", action: ok).keyboardShortcut(.defaultAction).disabled(password.isEmpty)
            }
        }
        .padding(20).frame(width: 420)
    }

    func ok() {
        Pref.d.set(remember, forKey: Pref.storeMasterInKeychain)
        store.submitPassword(prompt, password)
    }
}

/// File ▸ Export: confCons.xml (compatible mRemoteNG Windows) o CSV, todo o la carpeta seleccionada.
struct ExportSheet: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var format = 0
    @State private var onlySelected = false
    @State private var useMaster = false
    @State private var master = ""
    @State private var fullFile = false
    @State private var includePasswords = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Exportar conexiones").font(.headline)
            Picker("Formato", selection: $format) {
                Text("mRemoteNG XML (confCons.xml)").tag(0)
                Text("CSV").tag(1)
            }
            if let n = store.selectedNode {
                Toggle("Solo \"\(n.name)\"", isOn: $onlySelected)
            }
            if format == 0 {
                Toggle("Proteger con contraseña maestra", isOn: $useMaster)
                if useMaster { SecureField("Contraseña maestra", text: $master).textFieldStyle(.roundedBorder) }
                Toggle("Cifrar el archivo completo (FullFileEncryption)", isOn: $fullFile)
                Text("Se cifra con AES-256-GCM + PBKDF2 igual que mRemoteNG 1.76+.").font(.caption).foregroundStyle(.secondary)
            } else {
                Toggle("Incluir contraseñas en texto plano", isOn: $includePasswords)
                if includePasswords { Text("⚠️ El CSV contendrá contraseñas sin cifrar.").font(.caption).foregroundStyle(.orange) }
            }
            HStack {
                Spacer()
                Button("Cancelar") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Exportar…") { export() }.keyboardShortcut(.defaultAction).disabled(format == 0 && useMaster && master.isEmpty)
            }
        }
        .padding(20).frame(width: 460)
    }

    func export() {
        let p = NSSavePanel()
        p.nameFieldStringValue = format == 0 ? "confCons-export.xml" : "connections.csv"
        p.allowedContentTypes = format == 0 ? [.xml] : [.commaSeparatedText]
        guard p.runModal() == .OK, let u = p.url else { return }
        store.export(to: u, subtree: onlySelected ? store.selectedNode : nil, masterPassword: useMaster ? master : nil,
                     fullFile: fullFile, csv: format == 1, includePasswords: includePasswords)
        dismiss()
    }
}

/// Tools ▸ External Tools.
struct ExternalToolsView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var selection: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("External Tools").font(.headline)
            HSplitView {
                List(selection: $selection) {
                    ForEach(store.externalTools) { t in Text(t.displayName).tag(t.id) }
                }
                .frame(minWidth: 180)
                if let i = store.externalTools.firstIndex(where: { $0.id == selection }) {
                    Form {
                        TextField("Nombre", text: $store.externalTools[i].displayName)
                        TextField("Ejecutable", text: $store.externalTools[i].fileName)
                        TextField("Argumentos", text: $store.externalTools[i].arguments)
                        TextField("Directorio de trabajo", text: $store.externalTools[i].workingDir)
                        TextField("Categoría", text: $store.externalTools[i].category)
                        Toggle("Esperar a que termine", isOn: $store.externalTools[i].waitForExit)
                        Toggle("Integrar en pestaña (terminal)", isOn: $store.externalTools[i].tryIntegrate)
                        Toggle("Mostrar en la toolbar", isOn: $store.externalTools[i].showOnToolbar)
                        Text("Variables: %NAME% %HOSTNAME% %PORT% %USERNAME% %PASSWORD% %DOMAIN% %DESCRIPTION% %MACADDRESS% %USERFIELD% %PROTOCOL%\n%VAR% = escapado shell · %-VAR% = escapado para comillas dobles · %!VAR% = sin escapar")
                            .font(.caption).foregroundStyle(.secondary)
                        HStack {
                            Button("Ejecutar con la conexión seleccionada") {
                                store.runExternalTool(store.externalTools[i], node: store.selectedNode)
                            }.disabled(store.selectedNode == nil)
                        }
                    }
                    .padding()
                    .frame(minWidth: 380)
                } else {
                    Text("Selecciona una herramienta").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            HStack {
                Button { let t = ExternalTool(displayName: "Nueva herramienta", fileName: "/usr/bin/env"); store.externalTools.append(t); selection = t.id } label: { Image(systemName: "plus") }
                Button { store.externalTools.removeAll { $0.id == selection }; selection = nil } label: { Image(systemName: "minus") }.disabled(selection == nil)
                Spacer()
                Button("Cerrar") { store.saveExternalTools(); dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .frame(width: 720, height: 440)
        .onDisappear { store.saveExternalTools() }
    }
}
