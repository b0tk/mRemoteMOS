import SwiftUI
import AppKit
import MremoteMOSCore

/// Panel "Config" (Property Grid de mRemoteNG): propiedades agrupadas por categoría + modo Herencia.
struct ConfigInspectorView: View {
    @EnvironmentObject var store: AppStore
    @AppStorage(Pref.showAllProperties) private var showAll = false
    @State private var mode = 0 // 0 = Properties, 1 = Inheritance

    var body: some View {
        let _ = store.revision
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Picker("", selection: $mode) {
                    Text("Propiedades").tag(0)
                    Text("Herencia").tag(1)
                }
                .pickerStyle(.segmented).labelsHidden()
                .frame(maxWidth: 220)
                Spacer(minLength: 0)
                Toggle(isOn: $showAll) { Image(systemName: showAll ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle") }
                    .toggleStyle(.button).buttonStyle(.borderless)
                    .foregroundStyle(showAll ? Theme.accent : Color.secondary)
                    .help(showAll ? "Mostrando todas las propiedades" : "Mostrando solo las del protocolo (clic para ver todas)")
            }
            .padding(.horizontal, 12).frame(height: 40)
            if let node = store.selectedNode, node.kind != .root {
                HStack(spacing: 8) {
                    Image(systemName: ProtocolIcon.symbol(for: node)).foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(node.name).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                        Text(node.kind == .connection ? "\(node.protocolType.displayName) · \(node.hostname)" : "Carpeta · \(node.children.count) elementos")
                            .font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12).padding(.bottom, 8)
            }
            Rectangle().fill(Theme.hairline).frame(height: 1)
            if let node = store.selectedNode, node.kind != .root {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                        if mode == 0 { propertiesList(node) } else { inheritanceList(node) }
                    }
                }
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "slider.horizontal.3").font(.system(size: 26, weight: .light)).foregroundStyle(.tertiary)
                    Text("Selecciona una conexión o carpeta para ver sus propiedades.")
                        .font(.system(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    func visible(_ node: ConnectionNode) -> [PropertyDescriptor] {
        let p = node.protocolType
        return PropertySchema.all.filter { d in
            if node.isContainer { return showAll || d.applies(to: p) || d.category == .display || d.category == .connection }
            return showAll || d.applies(to: p)
        }
    }

    @ViewBuilder
    func propertiesList(_ node: ConnectionNode) -> some View {
        let props = visible(node)
        ForEach(PropertyCategory.allCases, id: \.self) { cat in
            let items = props.filter { $0.category == cat }
            if !items.isEmpty {
                Section(header: header(cat.rawValue)) {
                    ForEach(items) { d in PropertyRow(node: node, d: d).id("\(node.id)-\(d.key)") }
                }
            }
        }
    }

    @ViewBuilder
    func inheritanceList(_ node: ConnectionNode) -> some View {
        Section(header: header("Inherit")) {
            GridRowView(label: "Inherit Everything") {
                Toggle("", isOn: Binding(get: { node.inheritance.everything }, set: { store.setInheritAll(node, $0) })).labelsHidden()
            }
        }
        let props = visible(node).filter(\.inheritable)
        ForEach(PropertyCategory.allCases, id: \.self) { cat in
            let items = props.filter { $0.category == cat }
            if !items.isEmpty {
                Section(header: header(cat.rawValue)) {
                    ForEach(items) { d in
                        GridRowView(label: d.displayName) {
                            Toggle("", isOn: Binding(get: { node.isInherited(d.key) }, set: { store.setInherit(node, d.key, $0) })).labelsHidden()
                        }
                    }
                }
            }
        }
    }

    func header(_ s: String) -> some View {
        Text(s).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12).padding(.top, 12).padding(.bottom, 4)
            .background(Color(nsColor: .windowBackgroundColor))
    }
}

struct GridRowView<Content: View>: View {
    let label: String
    var help: String = ""
    var dim = false
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(spacing: 6) {
            Text(label).lineLimit(1).truncationMode(.tail)
                .foregroundStyle(dim ? .secondary : .primary)
                .frame(width: 128, alignment: .leading)
                .help(help.isEmpty ? label : help)
            content().frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.system(size: 12))
        .padding(.horizontal, 12).padding(.vertical, 3)
        .frame(minHeight: 26)
    }
}

/// Fila editable del Property Grid.
struct PropertyRow: View {
    @EnvironmentObject var store: AppStore
    let node: ConnectionNode
    let d: PropertyDescriptor
    @State private var text = ""
    @State private var reveal = false
    @FocusState private var focused: Bool

    var currentText: String { d.key == "Port" ? (node.rawValue("Port") ?? "") : node.value(d.key) }

    var inherited: Bool { node.isInherited(d.key) }

    var body: some View {
        GridRowView(label: d.displayName, help: helpText, dim: inherited) {
            HStack(spacing: 4) {
                editor.disabled(inherited)
                if d.inheritable && node.parent?.kind == .container {
                    Button {
                        store.setInherit(node, d.key, !inherited)
                    } label: {
                        Image(systemName: "arrow.turn.left.up").foregroundStyle(inherited ? Theme.accent : Color.secondary.opacity(0.35))
                    }
                    .buttonStyle(.borderless)
                    .help(inherited ? "Heredado de \(node.inheritanceSource(d.key)?.name ?? "la carpeta") — clic para editar localmente" : "Heredar de la carpeta padre")
                }
            }
        }
        .onAppear { text = currentText }
        .onChange(of: store.revision) { _, _ in if !focused, text != currentText { text = currentText } }
        .onChange(of: focused) { _, f in if !f, !inherited, text != currentText { commit() } }
    }

    var helpText: String {
        var s = d.help.isEmpty ? d.displayName : d.help
        s += "\nAtributo XML: \(d.xmlName)"
        return s
    }

    func commit() {
        if d.key == "Name" && text.trimmingCharacters(in: .whitespaces).isEmpty { text = node.name; return }
        store.setValue(node, d.key, text)
    }

    @ViewBuilder
    var editor: some View {
        switch d.kind {
        case .bool:
            Toggle("", isOn: Binding(get: { node.bool(d.key) }, set: { store.setValue(node, d.key, $0 ? "true" : "false") }))
                .labelsHidden().toggleStyle(.checkbox)
        case .choice(let opts):
            let cur = node.value(d.key)
            let all = opts.contains(cur) || cur.isEmpty ? opts : opts + [cur]
            Picker("", selection: Binding(get: { node.value(d.key) }, set: { store.setValue(node, d.key, $0) })) {
                ForEach(all, id: \.self) { o in Text(d.key == "Protocol" ? (ConnectionProtocol.parse(o)?.displayName ?? o) : o).tag(o) }
            }
            .labelsHidden().controlSize(.small)
        case .password:
            HStack(spacing: 2) {
                Group {
                    if reveal { TextField("", text: $text, onCommit: commit) } else { SecureField("", text: $text, onCommit: commit) }
                }
                .textFieldStyle(.plain).focused($focused)
                .onChange(of: text) { _, _ in if !inherited { store.setValue(node, d.key, text) } }
                Button { reveal.toggle() } label: { Image(systemName: reveal ? "eye.slash" : "eye") }.buttonStyle(.borderless)
            }
        case .int:
            TextField(d.key == "Port" ? String(node.protocolType.defaultPort) : "", text: $text, onCommit: commit)
                .textFieldStyle(.plain).focused($focused)
                .onChange(of: text) { _, v in
                    let f = v.filter(\.isNumber); if f != v { text = f }
                    if !inherited { store.setValue(node, d.key, f) }
                }
        case .multiline, .string:
            if d.key == "Hostname" && node.protocolType == .serial {
                HStack {
                    TextField("/dev/cu.usbserial-…", text: $text, onCommit: commit).textFieldStyle(.plain).focused($focused).focused($focused)
                    Menu("") {
                        ForEach(SerialPorts.list(), id: \.self) { p in Button(p) { text = p; commit() } }
                    }.menuStyle(.borderlessButton).frame(width: 20)
                }
                .onChange(of: text) { _, _ in store.setValue(node, d.key, text) }
            } else if (d.key == "ExtApp" || d.key == "PreExtApp" || d.key == "PostExtApp") {
                Picker("", selection: Binding(get: { node.value(d.key) }, set: { store.setValue(node, d.key, $0) })) {
                    Text("(ninguna)").tag("")
                    ForEach(store.externalTools) { t in Text(t.displayName).tag(t.displayName) }
                }.labelsHidden().controlSize(.small)
            } else {
                TextField("", text: $text, onCommit: commit)
                    .textFieldStyle(.plain).focused($focused)
                    .onChange(of: text) { _, _ in if !inherited && d.key != "Name" { store.setValue(node, d.key, text) } }
            }
        }
    }
}

enum SerialPorts {
    static func list() -> [String] {
        let items = (try? FileManager.default.contentsOfDirectory(atPath: "/dev")) ?? []
        return items.filter { $0.hasPrefix("cu.") }.map { "/dev/\($0)" }.sorted()
    }
}
