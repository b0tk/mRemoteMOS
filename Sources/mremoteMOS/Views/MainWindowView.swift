import SwiftUI
import AppKit
import MremoteMOSCore

/// Layout principal: barra lateral de conexiones (translúcida), área de sesiones al centro con el registro
/// plegable debajo e inspector de propiedades a la derecha. Se adapta al ancho: en ventanas estrechas
/// oculta primero el inspector y después la barra lateral (se pueden volver a mostrar desde la barra de herramientas).
struct MainWindowView: View {
    @EnvironmentObject var store: AppStore
    @State private var autoHidConfig = false
    @State private var autoHidSidebar = false

    static let inspectorBreakpoint: CGFloat = 1080
    static let sidebarBreakpoint: CGFloat = 700

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                HSplitView {
                    if store.showConnections {
                        ConnectionsPanel()
                            .frame(minWidth: 220, idealWidth: 280, maxWidth: 460)
                            .background(VisualEffect(material: .sidebar).ignoresSafeArea())
                    }
                    VSplitView {
                        SessionsDockView().frame(minHeight: 200)
                        if store.showNotifications {
                            NotificationsView().frame(minHeight: 80, idealHeight: 130, maxHeight: 400)
                        }
                    }
                    .frame(minWidth: 360)
                    .layoutPriority(1)
                    if store.showConfig {
                        ConfigInspectorView()
                            .frame(minWidth: 260, idealWidth: 320, maxWidth: 480)
                            .background(Color(nsColor: .windowBackgroundColor))
                    }
                }
                StatusBar()
            }
            .onAppear { adapt(to: geo.size.width) }
            .onChange(of: geo.size.width) { _, w in adapt(to: w) }
        }
        .toolbar { MainToolbar() }
        .tint(Theme.accent)
        .sheet(item: $store.passwordPrompt) { p in PasswordPromptSheet(prompt: p) }
        .sheet(isPresented: $store.showExport) { ExportSheet() }
        .sheet(isPresented: $store.showExternalTools) { ExternalToolsView() }
    }

    /// Oculta paneles automáticamente al estrechar la ventana y los restaura al ensancharla
    /// (solo los que se ocultaron solos; si el usuario los cerró a mano, se respeta).
    private func adapt(to w: CGFloat) {
        if w < Self.inspectorBreakpoint {
            if store.showConfig { store.showConfig = false; autoHidConfig = true }
        } else if autoHidConfig {
            store.showConfig = true; autoHidConfig = false
        }
        if w < Self.sidebarBreakpoint {
            if store.showConnections { store.showConnections = false; autoHidSidebar = true }
        } else if autoHidSidebar {
            store.showConnections = true; autoHidSidebar = false
        }
    }
}

/// Barra de herramientas nativa (unificada con el título): conexión rápida al centro, acciones a los lados.
struct MainToolbar: ToolbarContent {
    @ObservedObject var store = AppStore.shared

    var body: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            Button { withAnimation(.easeOut(duration: 0.18)) { store.showConnections.toggle() } } label: {
                Label("Conexiones", systemImage: "sidebar.left")
            }
            .help("Mostrar u ocultar conexiones (⌥⌘1)")
        }
        ToolbarItem(placement: .navigation) {
            Menu {
                Button("Nueva conexión") { store.newConnection() }
                Button("Nueva carpeta") { store.newFolder() }
                Divider()
                Button("Importar confCons.xml…") { FileActions.importXML() }
                Button("Importar CSV…") { FileActions.importCSV() }
                Button("Importar ~/.ssh/config") { store.importSSHConfig() }
                Divider()
                Button("Exportar…") { store.showExport = true }
            } label: { Label("Nuevo", systemImage: "plus") } primaryAction: { store.newConnection() }
            .help("Nueva conexión (⌘N) · mantén pulsado para más opciones")
        }
        ToolbarItem(placement: .principal) { QuickConnectField() }
        ToolbarItemGroup(placement: .primaryAction) {
            Button { store.save() } label: {
                Label("Guardar", systemImage: store.dirty ? "circle.inset.filled" : "checkmark.circle")
            }
            .help(store.dirty ? "Hay cambios sin guardar (⌘S)" : "Todo guardado")
            if !store.externalTools.isEmpty {
                Menu {
                    ForEach(store.externalTools) { t in
                        Button(t.displayName) { store.runExternalTool(t, node: store.selectedNode) }
                    }
                    Divider()
                    Button("External Tools…") { store.showExternalTools = true }
                } label: { Label("Herramientas", systemImage: "hammer") }
                .help("Herramientas externas")
            }
            Picker("Disposición", selection: $store.layout) {
                Label("Pestañas", systemImage: "rectangle.topthird.inset.filled").tag(DockLayout.tabs)
                Label("Lado a lado", systemImage: "rectangle.split.2x1").tag(DockLayout.splitHorizontal)
                Label("Apiladas", systemImage: "rectangle.split.1x2").tag(DockLayout.splitVertical)
            }
            .pickerStyle(.segmented)
            .help("Disposición de las sesiones")
            Button { withAnimation(.easeOut(duration: 0.18)) { store.showConfig.toggle() } } label: {
                Label("Propiedades", systemImage: "sidebar.right")
            }
            .help("Mostrar u ocultar propiedades (⌥⌘2)")
        }
    }
}

/// Conexión rápida: protocolo + destino + historial, en un único campo compacto.
struct QuickConnectField: View {
    @ObservedObject var store = AppStore.shared
    @State private var quickText = ""
    @AppStorage("quickProto") private var quickProto = "SSH2"

    var body: some View {
        HStack(spacing: 0) {
            Menu {
                Picker("Protocolo", selection: $quickProto) {
                    ForEach(ConnectionProtocol.allCases.filter { $0 != .intApp }) { p in Text(p.displayName).tag(p.rawValue) }
                }
                .pickerStyle(.inline)
            } label: {
                Text(ConnectionProtocol.parse(quickProto)?.displayName ?? quickProto)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .padding(.leading, 9).padding(.trailing, 6)
            .help("Protocolo de la conexión rápida")

            Rectangle().fill(Theme.hairline).frame(width: 1, height: 14)

            TextField(quickProto == "Serial" ? "/dev/cu.usbserial-xxxx" : "Conexión rápida: usuario@host:puerto", text: $quickText)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .padding(.horizontal, 8)
                .onSubmit(connectQuick)

            Menu {
                if store.quickHistory.isEmpty { Text("Sin historial") }
                ForEach(store.quickHistory, id: \.self) { h in
                    let parts = h.split(separator: "|", maxSplits: 1).map(String.init)
                    Button(h.replacingOccurrences(of: "|", with: "  ")) {
                        if parts.count == 2 { quickProto = parts[0]; quickText = parts[1]; connectQuick() }
                    }
                }
                if !store.quickHistory.isEmpty {
                    Divider()
                    Button("Borrar historial") { store.quickHistory = []; Pref.d.set([String](), forKey: Pref.quickHistory) }
                }
            } label: { Image(systemName: "clock") }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .foregroundStyle(.secondary)
            .help("Historial de conexiones rápidas")

            Button(action: connectQuick) {
                Image(systemName: "arrow.right.circle.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(quickText.isEmpty ? Color.secondary.opacity(0.5) : Theme.accent)
            }
            .buttonStyle(.borderless)
            .disabled(quickText.isEmpty)
            .padding(.horizontal, 6)
            .help("Conectar (↩)")
        }
        .frame(minWidth: 220, idealWidth: 380, maxWidth: 460)
        .frame(height: 26)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color(nsColor: .textBackgroundColor).opacity(0.75)))
        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Theme.hairline))
    }

    func connectQuick() {
        guard !quickText.isEmpty else { return }
        store.quickConnect(quickText, protocolName: quickProto)
    }
}

/// Dock central: pestañas agrupadas por panel, con modos pestañas / lado a lado / apiladas.
struct SessionsDockView: View {
    @EnvironmentObject var store: AppStore
    @State private var activePanel = "General"

    var panelSessions: [SessionController] {
        store.sessions.filter { $0.panel == currentPanel }
    }

    var currentPanel: String {
        let ps = store.panels
        return ps.contains(activePanel) ? activePanel : (ps.first ?? "General")
    }

    var body: some View {
        VStack(spacing: 0) {
            if !store.sessions.isEmpty {
                HStack(spacing: 0) {
                    if store.panels.count > 1 {
                        Picker("Panel", selection: Binding(get: { currentPanel }, set: { p in
                            activePanel = p
                            if let s = store.sessions.first(where: { $0.panel == p }) { store.select(session: s) }
                        })) {
                            ForEach(store.panels, id: \.self) { Text($0).tag($0) }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .fixedSize()
                        .padding(.leading, 8)
                        .help("Panel de pestañas")
                        Rectangle().fill(Theme.hairline).frame(width: 1, height: 16).padding(.leading, 6)
                    }
                    TabStrip(sessions: panelSessions)
                }
                .frame(height: 34)
                .background(Color(nsColor: .windowBackgroundColor))
                Rectangle().fill(Theme.hairline).frame(height: 1)
            }
            content
        }
        .onChange(of: store.selectedSessionID) { _, _ in
            if let s = store.selectedSession { activePanel = s.panel }
        }
    }

    @ViewBuilder
    var content: some View {
        let sessions = panelSessions
        if store.sessions.isEmpty {
            WelcomeView()
        } else if store.layout == .tabs || sessions.count < 2 {
            ZStack {
                ForEach(store.sessions) { s in
                    let visible = s.id == (sessions.contains { $0.id == store.selectedSessionID } ? store.selectedSessionID : sessions.first?.id)
                    SessionHost(session: s)
                        .opacity(visible ? 1 : 0)
                        .allowsHitTesting(visible)
                        .zIndex(visible ? 1 : 0)
                }
            }
        } else if store.layout == .splitHorizontal {
            HSplitView { ForEach(sessions) { s in SessionPane(session: s) } }
        } else {
            VSplitView { ForEach(sessions) { s in SessionPane(session: s) } }
        }
    }
}

/// Panel con cabecera para los modos divididos. El activo se marca con una línea de acento.
struct SessionPane: View {
    @EnvironmentObject var store: AppStore
    @ObservedObject var session: SessionController
    var body: some View {
        let active = store.selectedSessionID == session.id
        VStack(spacing: 0) {
            HStack(spacing: 7) {
                StatusDot(state: session.state)
                Text(session.title).font(.system(size: 11, weight: active ? .semibold : .regular)).lineLimit(1)
                Spacer()
                Button { store.closeSession(session) } label: { Image(systemName: "xmark").font(.system(size: 9, weight: .semibold)) }
                    .buttonStyle(.borderless).foregroundStyle(.secondary).help("Cerrar")
            }
            .padding(.horizontal, 10).frame(height: 26)
            .background(Theme.raised)
            .overlay(alignment: .bottom) { Rectangle().fill(active ? Theme.accent : Theme.hairline).frame(height: active ? 2 : 1) }
            .contentShape(Rectangle())
            .onTapGesture { store.select(session: session) }
            SessionHost(session: session)
        }
        .frame(minWidth: 200, minHeight: 120)
    }
}

struct TabStrip: View {
    @EnvironmentObject var store: AppStore
    let sessions: [SessionController]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 2) {
                ForEach(sessions) { s in TabItem(session: s, selected: s.id == store.selectedSessionID) }
            }
            .padding(.horizontal, 6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Pestaña: el estado lo indica solo el punto; la pestaña activa se eleva y lleva una línea de acento.
struct TabItem: View {
    @EnvironmentObject var store: AppStore
    @ObservedObject var session: SessionController
    let selected: Bool
    @State private var hover = false

    var body: some View {
        HStack(spacing: 7) {
            StatusDot(state: session.state)
            Text(session.title)
                .lineLimit(1)
                .font(.system(size: 12, weight: selected ? .medium : .regular))
                .foregroundStyle(selected ? .primary : .secondary)
            Button { store.closeSession(session) } label: {
                Image(systemName: "xmark").font(.system(size: 8, weight: .bold))
                    .frame(width: 14, height: 14)
                    .background(Circle().fill(Color.primary.opacity(hover ? 0.08 : 0)))
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .opacity(hover || selected ? 1 : 0)
            .help("Cerrar pestaña (⌘W)")
        }
        .padding(.leading, 10).padding(.trailing, 6)
        .frame(height: 26)
        .frame(maxWidth: 220)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(selected ? Theme.raised : (hover ? Color.primary.opacity(0.05) : .clear))
                .shadow(color: .black.opacity(selected ? 0.08 : 0), radius: 1, y: 0.5)
        )
        .overlay(alignment: .bottom) {
            if selected { Capsule().fill(Theme.accent).frame(height: 2).padding(.horizontal, 8) }
        }
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture { store.select(session: session) }
        .contextMenu {
            Button("Reconectar") { session.reconnect() }
            Button("Desconectar") { session.disconnect() }
            Divider()
            Button("Duplicar pestaña") { store.connect(session.node) }
            if store.tree.find(id: session.node.id) == nil { Button("Guardar en el árbol") { store.saveQuickConnect(session) } }
            Menu("Mover a panel") {
                ForEach(store.panels, id: \.self) { p in Button(p) { session.panel = p; store.objectWillChange.send() } }
                Button("Nuevo panel") { session.panel = "Panel \(store.panels.count + 1)"; store.objectWillChange.send() }
            }
            Menu("Enviar texto") {
                Button("Enter") { session.send(text: "\r") }
                Button("terminal length 0") { session.send(text: "terminal length 0\r") }
                Button("show running-config") { session.send(text: "show running-config\r") }
                Button("Pegar portapapeles") { session.send(text: NSPasteboard.general.string(forType: .string) ?? "") }
            }
            Divider()
            Button("Cerrar") { store.closeSession(session) }
            Button("Cerrar las demás") { store.sessions.filter { $0 !== session }.forEach { store.closeSession($0, confirm: false) } }
        }
        .help("\(session.node.protocolType.rawValue) \(session.node.hostname):\(session.node.port) — \(session.state.label)")
    }
}

/// Aloja el NSView persistente de la sesión dentro de un contenedor nuevo en cada `make` (evita conflictos al cambiar de layout).
struct SessionHost: NSViewRepresentable {
    let session: SessionController
    func makeNSView(context: Context) -> NSView {
        let c = NSView()
        attach(session.view, to: c)
        return c
    }
    func updateNSView(_ nsView: NSView, context: Context) {
        if session.view.superview !== nsView { attach(session.view, to: nsView) }
    }
    private func attach(_ v: NSView, to c: NSView) {
        v.removeFromSuperview()
        v.translatesAutoresizingMaskIntoConstraints = false
        c.addSubview(v)
        NSLayoutConstraint.activate([
            v.leadingAnchor.constraint(equalTo: c.leadingAnchor), v.trailingAnchor.constraint(equalTo: c.trailingAnchor),
            v.topAnchor.constraint(equalTo: c.topAnchor), v.bottomAnchor.constraint(equalTo: c.bottomAnchor),
        ])
    }
}

/// Pantalla vacía: invita a actuar (abrir una conexión, importar o crear una).
struct WelcomeView: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        VStack(spacing: 22) {
            Image(systemName: "point.3.connected.trianglepath.dotted")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(Theme.accent)
            VStack(spacing: 6) {
                Text("mremoteMOS").font(.system(size: 26, weight: .semibold))
                Text(store.tree.allConnections.isEmpty
                     ? "Importa tu confCons.xml de mRemoteNG o crea tu primera conexión."
                     : "Abre una conexión con doble clic en la barra lateral, o escribe un host en Conexión rápida.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { actions }
                VStack(spacing: 8) { actions }
            }
            .controlSize(.large)
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
                shortcut("⌘↩", "Conectar la selección")
                shortcut("⇧⌘R", "Reconectar")
                shortcut("⌘W", "Cerrar pestaña")
                shortcut("⌘F", "Buscar conexión")
            }
            .font(.system(size: 12))
            .padding(.top, 6)
            Text(store.fileURL.path)
                .font(.system(size: 10)).foregroundStyle(.tertiary)
                .textSelection(.enabled).lineLimit(1).truncationMode(.middle)
                .frame(maxWidth: 460)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor).opacity(0.35))
    }

    @ViewBuilder var actions: some View {
        Button { store.newConnection() } label: { Label("Nueva conexión", systemImage: "plus") }
            .buttonStyle(.borderedProminent)
        Button { FileActions.importXML() } label: { Label("Importar confCons.xml", systemImage: "square.and.arrow.down") }
        Button { FileActions.openFile() } label: { Label("Abrir archivo…", systemImage: "folder") }
    }

    func shortcut(_ keys: String, _ text: String) -> some View {
        GridRow {
            Text(keys).font(.system(size: 12, design: .rounded).weight(.medium)).foregroundStyle(.secondary)
                .gridColumnAlignment(.trailing)
            Text(text).foregroundStyle(.secondary)
        }
    }
}

/// Registro de actividad (antes "Errors and Infos"). Solo los errores usan color.
struct NotificationsView: View {
    @EnvironmentObject var store: AppStore
    static let df: DateFormatter = { let d = DateFormatter(); d.dateFormat = "HH:mm:ss"; return d }()

    var body: some View {
        let errors = store.logs.filter { $0.level == .error }.count
        VStack(spacing: 0) {
            PaneHeader(title: "Registro") {
                if errors > 0 {
                    Text(errors == 1 ? "1 error" : "\(errors) errores")
                        .font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.danger)
                }
                Button("Copiar") {
                    let s = store.logs.map { "\(Self.df.string(from: $0.date)) [\($0.level.rawValue)] \($0.message)" }.joined(separator: "\n")
                    NSPasteboard.general.clearContents(); NSPasteboard.general.setString(s, forType: .string)
                }
                .font(.system(size: 11))
                Button("Limpiar") { store.logs.removeAll() }.font(.system(size: 11))
                Button { store.showNotifications = false } label: { Image(systemName: "chevron.down") }
                    .help("Ocultar registro (⌥⌘3)")
            }
            .background(Theme.raised)
            .overlay(alignment: .top) { Rectangle().fill(Theme.hairline).frame(height: 1) }
            ScrollViewReader { proxy in
                List(store.logs) { e in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: e.level == .error ? "xmark.octagon.fill" : e.level == .warning ? "exclamationmark.triangle" : "circle")
                            .font(.system(size: e.level == .info ? 5 : 10))
                            .foregroundStyle(e.level == .error ? Theme.danger : Color.secondary)
                            .frame(width: 12)
                        Text(Self.df.string(from: e.date)).foregroundStyle(.tertiary).monospacedDigit()
                        Text(e.message).textSelection(.enabled)
                            .foregroundStyle(e.level == .error ? Theme.danger : Color.primary)
                    }
                    .font(.system(size: 11))
                    .id(e.id)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .onChange(of: store.logs.count) { _, _ in if let l = store.logs.last { proxy.scrollTo(l.id) } }
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }
}

struct StatusBar: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        let active = store.sessions.filter { $0.state == .connected }.count
        let errors = store.logs.filter { $0.level == .error }.count
        HStack(spacing: 14) {
            if store.isProtected { Image(systemName: "lock.fill").help("Protegido con contraseña maestra") }
            Text("\(store.tree.allConnections.count) conexiones")
            Spacer()
            if active > 0 {
                HStack(spacing: 5) { Circle().fill(Theme.accent).frame(width: 6, height: 6); Text(active == 1 ? "1 sesión activa" : "\(active) sesiones activas") }
            }
            Button { store.showNotifications.toggle() } label: {
                HStack(spacing: 4) {
                    Image(systemName: "text.alignleft")
                    if errors > 0 { Text("\(errors)").foregroundStyle(Theme.danger) }
                }
            }
            .buttonStyle(.borderless)
            .help(store.showNotifications ? "Ocultar registro (⌥⌘3)" : "Mostrar registro (⌥⌘3)")
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .frame(height: 24)
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay(alignment: .top) { Rectangle().fill(Theme.hairline).frame(height: 1) }
    }
}
