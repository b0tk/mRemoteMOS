import SwiftUI
import AppKit
import MremoteMOSCore

/// Barra lateral de conexiones: buscador + árbol. Iconos monocromos; el acento solo marca lo activo.
struct ConnectionsPanel: View {
    @EnvironmentObject var store: AppStore
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").font(.system(size: 11)).foregroundStyle(.secondary)
                TextField("Buscar nombre, host o descripción", text: $store.filterText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .focused($searchFocused)
                if !store.filterText.isEmpty {
                    Button { store.filterText = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.borderless).foregroundStyle(.secondary).help("Borrar búsqueda")
                }
            }
            .padding(.horizontal, 8).frame(height: 26)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.primary.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(searchFocused ? Theme.accent.opacity(0.7) : .clear, lineWidth: 1.5))
            .padding(.horizontal, 10).padding(.top, 10).padding(.bottom, 4)

            PaneHeader(title: "Conexiones") {
                Button { store.newConnection() } label: { Image(systemName: "plus") }.help("Nueva conexión (⌘N)")
                Button { store.newFolder() } label: { Image(systemName: "folder.badge.plus") }.help("Nueva carpeta (⇧⌘N)")
                Menu {
                    Button("Ordenar A → Z") { store.sort(ascending: true) }
                    Button("Ordenar Z → A") { store.sort(ascending: false) }
                    Divider()
                    Button("Expandir todo") { store.tree.allContainers.forEach { $0.expanded = true }; store.touch(save: false) }
                    Button("Contraer todo") { store.tree.allContainers.forEach { $0.expanded = false }; store.touch(save: false) }
                } label: { Image(systemName: "ellipsis.circle") }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .help("Ordenar y expandir")
            }
            .foregroundStyle(.secondary)
            ConnectionsOutline(store: store, revision: store.revision, filter: store.filterText, renameToken: store.renameToken)
        }
        .onChange(of: store.searchFocusToken) { _, _ in searchFocused = true }
    }
}

enum ProtocolIcon {
    static func symbol(for node: ConnectionNode) -> String {
        if node.kind == .container { return node.expanded ? "folder" : "folder.fill" }
        switch node.value("Icon") {
        case "Switch": return "switch.2"
        case "Router": return "point.3.connected.trianglepath.dotted"
        case "Firewall": return "flame"
        case "Server": return "server.rack"
        case "Database": return "cylinder"
        case "Printer": return "printer"
        case "WiFi": return "wifi"
        default: break
        }
        switch node.protocolType {
        case .ssh1, .ssh2: return "terminal"
        case .telnet, .rlogin, .raw: return "apple.terminal"
        case .serial: return "cable.connector"
        case .http, .https: return "globe"
        case .rdp: return "display"
        case .vnc: return "rectangle.on.rectangle"
        case .ica: return "server.rack"
        case .powerShell: return "chevron.left.forwardslash.chevron.right"
        case .intApp: return "hammer"
        }
    }

    /// Un único tono para todos los iconos: la forma distingue el tipo, no el color.
    static func color(for node: ConnectionNode) -> NSColor { .secondaryLabelColor }
}

private let dragType = NSPasteboard.PasteboardType("local.mremotemos.node")

struct ConnectionsOutline: NSViewRepresentable {
    let store: AppStore
    let revision: Int
    let filter: String
    let renameToken: Int

    func makeCoordinator() -> Coordinator { Coordinator(store: store) }

    func makeNSView(context: Context) -> NSScrollView {
        let ov = MOSOutlineView()
        let col = NSTableColumn(identifier: .init("name"))
        col.isEditable = true
        ov.addTableColumn(col)
        ov.outlineTableColumn = col
        ov.headerView = nil
        ov.rowSizeStyle = .default
        ov.style = .sourceList
        ov.rowHeight = 24
        ov.intercellSpacing = NSSize(width: 0, height: 2)
        ov.floatsGroupRows = false
        ov.allowsMultipleSelection = false
        ov.autoresizesOutlineColumn = true
        ov.dataSource = context.coordinator
        ov.delegate = context.coordinator
        ov.target = context.coordinator
        ov.doubleAction = #selector(Coordinator.doubleClick(_:))
        ov.registerForDraggedTypes([dragType])
        ov.setDraggingSourceOperationMask(.move, forLocal: true)
        ov.menu = NSMenu()
        ov.menu?.delegate = context.coordinator
        ov.coordinator = context.coordinator
        context.coordinator.outline = ov
        let sv = NSScrollView()
        sv.documentView = ov
        sv.hasVerticalScroller = true
        sv.autohidesScrollers = true
        sv.drawsBackground = false
        context.coordinator.reload()
        return sv
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {
        let c = context.coordinator
        let filterChanged = c.filter != filter
        c.filter = filter
        if c.lastRevision != revision || filterChanged {
            c.lastRevision = revision
            c.reload()
        }
        if c.lastRenameToken != renameToken {
            c.lastRenameToken = renameToken
            DispatchQueue.main.async { c.beginRenameSelected() }
        }
    }

    final class Coordinator: NSObject, NSOutlineViewDataSource, NSOutlineViewDelegate, NSMenuDelegate, NSTextFieldDelegate {
        let store: AppStore
        weak var outline: MOSOutlineView?
        var filter = ""
        var lastRevision = -1
        var lastRenameToken = 0
        private var reloading = false

        init(store: AppStore) { self.store = store }

        var filtering: Bool { !filter.trimmingCharacters(in: .whitespaces).isEmpty }

        func children(of item: Any?) -> [ConnectionNode] {
            if filtering { return item == nil ? store.tree.filter(filter) : [] }
            let n = (item as? ConnectionNode) ?? store.tree.root
            return n.children
        }

        func reload() {
            guard let ov = outline else { return }
            reloading = true
            ov.reloadData()
            if !filtering {
                func expand(_ n: ConnectionNode) {
                    for c in n.children where c.isContainer {
                        if c.expanded { ov.expandItem(c); expand(c) } else { ov.collapseItem(c) }
                    }
                }
                expand(store.tree.root)
            }
            if let id = store.selectedNodeID, let n = store.tree.find(id: id) {
                var p = n.parent
                while let x = p, x.kind != .root { ov.expandItem(x); p = x.parent }
                let row = ov.row(forItem: n)
                if row >= 0 { ov.selectRowIndexes([row], byExtendingSelection: false); ov.scrollRowToVisible(row) }
            } else { ov.deselectAll(nil) }
            reloading = false
        }

        // MARK: Data source
        func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int { children(of: item).count }
        func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any { children(of: item)[index] }
        func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
            guard !filtering, let n = item as? ConnectionNode else { return false }
            return n.isContainer && !n.children.isEmpty
        }

        func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
            guard let n = item as? ConnectionNode else { return nil }
            let id = NSUserInterfaceItemIdentifier("cell")
            let cell = (outlineView.makeView(withIdentifier: id, owner: self) as? NSTableCellView) ?? {
                let c = NSTableCellView()
                c.identifier = id
                let iv = NSImageView(); iv.translatesAutoresizingMaskIntoConstraints = false
                let tf = NSTextField(labelWithString: ""); tf.translatesAutoresizingMaskIntoConstraints = false
                tf.lineBreakMode = .byTruncatingTail
                tf.isEditable = false
                tf.delegate = self
                c.addSubview(iv); c.addSubview(tf)
                c.imageView = iv; c.textField = tf
                NSLayoutConstraint.activate([
                    iv.leadingAnchor.constraint(equalTo: c.leadingAnchor, constant: 2),
                    iv.centerYAnchor.constraint(equalTo: c.centerYAnchor),
                    iv.widthAnchor.constraint(equalToConstant: 16), iv.heightAnchor.constraint(equalToConstant: 16),
                    tf.leadingAnchor.constraint(equalTo: iv.trailingAnchor, constant: 6),
                    tf.trailingAnchor.constraint(equalTo: c.trailingAnchor, constant: -2),
                    tf.centerYAnchor.constraint(equalTo: c.centerYAnchor),
                ])
                return c
            }()
            let img = NSImage(systemSymbolName: ProtocolIcon.symbol(for: n), accessibilityDescription: nil)
            cell.imageView?.image = img
            let open = store.sessions.contains { $0.node === n && $0.state == .connected }
            cell.imageView?.contentTintColor = open ? Theme.accentNS : ProtocolIcon.color(for: n)
            cell.textField?.stringValue = filtering ? "\(n.name)  —  \(n.path.dropLast().joined(separator: "/"))" : n.name
            cell.textField?.font = .systemFont(ofSize: 13, weight: open ? .semibold : .regular)
            cell.textField?.textColor = .labelColor   // evita el tinte azul del sistema al perder el foco
            cell.toolTip = n.kind == .connection ? "\(n.protocolType.rawValue) \(n.hostname):\(n.port)\n\(n.descriptionText)" : n.descriptionText
            return cell
        }

        func outlineView(_ outlineView: NSOutlineView, rowViewForItem item: Any) -> NSTableRowView? { AccentRowView() }

        func outlineViewSelectionDidChange(_ notification: Notification) {
            guard !reloading, let ov = outline else { return }
            let n = ov.item(atRow: ov.selectedRow) as? ConnectionNode
            if store.selectedNodeID != n?.id { store.selectedNodeID = n?.id }
        }

        func outlineViewItemDidExpand(_ notification: Notification) {
            guard !reloading, let n = notification.userInfo?["NSObject"] as? ConnectionNode else { return }
            if !n.expanded { n.expanded = true; store.markDirty() }
        }
        func outlineViewItemDidCollapse(_ notification: Notification) {
            guard !reloading, let n = notification.userInfo?["NSObject"] as? ConnectionNode else { return }
            if n.expanded { n.expanded = false; store.markDirty() }
        }

        @objc func doubleClick(_ sender: Any?) {
            guard let ov = outline, ov.clickedRow >= 0, let n = ov.item(atRow: ov.clickedRow) as? ConnectionNode else { return }
            if n.kind == .connection { store.connect(n) }
            else if ov.isItemExpanded(n) { ov.collapseItem(n) } else { ov.expandItem(n) }
        }

        func connectSelected() {
            if let n = store.selectedNode, n.kind == .connection { store.connect(n) }
        }

        // MARK: Rename inline
        func beginRenameSelected() {
            guard let ov = outline, ov.selectedRow >= 0,
                  let cell = ov.view(atColumn: 0, row: ov.selectedRow, makeIfNecessary: true) as? NSTableCellView,
                  let tf = cell.textField else { return }
            tf.isEditable = true
            ov.window?.makeFirstResponder(tf)
            tf.currentEditor()?.selectAll(nil)
        }

        func controlTextDidEndEditing(_ obj: Notification) {
            guard let tf = obj.object as? NSTextField, let ov = outline else { return }
            tf.isEditable = false
            let row = ov.row(for: tf)
            guard row >= 0, let n = ov.item(atRow: row) as? ConnectionNode else { return }
            let name = tf.stringValue.trimmingCharacters(in: .whitespaces)
            if !name.isEmpty, name != n.name { store.setValue(n, "Name", name) } else { tf.stringValue = n.name }
            ov.window?.makeFirstResponder(ov)
        }

        // MARK: Drag & drop
        func outlineView(_ outlineView: NSOutlineView, pasteboardWriterForItem item: Any) -> NSPasteboardWriting? {
            guard !filtering, let n = item as? ConnectionNode else { return nil }
            let pi = NSPasteboardItem()
            pi.setString(n.id, forType: dragType)
            return pi
        }

        func outlineView(_ outlineView: NSOutlineView, validateDrop info: NSDraggingInfo, proposedItem item: Any?, proposedChildIndex index: Int) -> NSDragOperation {
            guard let id = info.draggingPasteboard.string(forType: dragType), let src = store.tree.find(id: id) else { return [] }
            var target = (item as? ConnectionNode) ?? store.tree.root
            if target.kind == .connection {
                // Soltar sobre una conexión = insertar junto a ella.
                guard let p = target.parent else { return [] }
                let i = p.children.firstIndex { $0 === target } ?? 0
                outlineView.setDropItem(p.kind == .root ? nil : p, dropChildIndex: i + 1)
                target = p
            }
            if target === src || target.isDescendant(of: src) { return [] }
            return .move
        }

        func outlineView(_ outlineView: NSOutlineView, acceptDrop info: NSDraggingInfo, item: Any?, childIndex index: Int) -> Bool {
            guard let id = info.draggingPasteboard.string(forType: dragType), let src = store.tree.find(id: id) else { return false }
            let target = (item as? ConnectionNode) ?? store.tree.root
            target.expanded = true
            store.move(src, into: target, at: index == NSOutlineViewDropOnItemIndex ? nil : index)
            store.selectedNodeID = src.id
            return true
        }

        // MARK: Menú contextual
        func menuNeedsUpdate(_ menu: NSMenu) {
            menu.removeAllItems()
            guard let ov = outline else { return }
            let row = ov.clickedRow
            if row >= 0, let n = ov.item(atRow: row) as? ConnectionNode {
                store.selectedNodeID = n.id
                ov.selectRowIndexes([row], byExtendingSelection: false)
                build(menu, for: n)
            } else {
                store.selectedNodeID = nil
                ov.deselectAll(nil)
                add(menu, "Nueva conexión", "plus.rectangle") { [store] in store.newConnection() }
                add(menu, "Nueva carpeta", "folder.badge.plus") { [store] in store.newFolder() }
                menu.addItem(.separator())
                add(menu, "Importar confCons.xml…", "square.and.arrow.down") { FileActions.importXML() }
            }
        }

        private func build(_ menu: NSMenu, for n: ConnectionNode) {
            add(menu, n.isContainer ? "Conectar todo" : "Conectar", "bolt.horizontal") { [store] in store.connect(n) }
            let opts = NSMenuItem(title: "Conectar con opciones", action: nil, keyEquivalent: "")
            let sub = NSMenu()
            add(sub, "Sin credenciales", nil) { [store] in store.connect(n, options: .init(noCredentials: true)) }
            add(sub, "Forzar Cisco Legacy (SSH)", nil) { [store] in store.connect(n, options: .init(forceCiscoLegacy: true)) }
            add(sub, "En un panel nuevo", nil) { [store] in store.connect(n, options: .init(panel: "Panel \(store.panels.count + 1)")) }
            opts.submenu = sub
            menu.addItem(opts)
            if !store.externalTools.isEmpty {
                let tools = NSMenuItem(title: "Herramientas externas", action: nil, keyEquivalent: "")
                let tm = NSMenu()
                for t in store.externalTools { add(tm, t.displayName, nil) { [store] in store.runExternalTool(t, node: n) } }
                tools.submenu = tm
                menu.addItem(tools)
            }
            menu.addItem(.separator())
            add(menu, "Nueva conexión", "plus.rectangle") { [store] in store.newConnection() }
            add(menu, "Nueva carpeta", "folder.badge.plus") { [store] in store.newFolder() }
            menu.addItem(.separator())
            add(menu, "Renombrar", "pencil") { [weak self] in self?.beginRenameSelected() }
            add(menu, "Duplicar", "plus.square.on.square") { [store] in store.duplicate(n) }
            add(menu, "Eliminar", "trash") { [store] in store.delete(n) }
            menu.addItem(.separator())
            add(menu, "Subir", "arrow.up") { [store] in store.moveUp(n) }
            add(menu, "Bajar", "arrow.down") { [store] in store.moveDown(n) }
            if n.isContainer {
                add(menu, "Ordenar A→Z", "textformat") { [store] in store.tree.sort(n, ascending: true); store.touch() }
            }
            menu.addItem(.separator())
            let legacyOn = n.bool("NMCiscoLegacy")
            let li = add(menu, "Cisco Legacy Crypto", "lock.open") { [store] in
                store.setInherit(n, "NMCiscoLegacy", false)
                store.setValue(n, "NMCiscoLegacy", legacyOn ? "false" : "true")
            }
            li.state = legacyOn ? .on : .off
            add(menu, "Heredar todo de la carpeta", "arrow.turn.left.up") { [store] in store.setInheritAll(n, true) }
            menu.addItem(.separator())
            add(menu, "Exportar…", "square.and.arrow.up") { [store] in store.selectedNodeID = n.id; store.showExport = true }
            if n.kind == .connection {
                add(menu, "Copiar hostname", "doc.on.doc") {
                    NSPasteboard.general.clearContents(); NSPasteboard.general.setString(n.hostname, forType: .string)
                }
            }
        }

        @discardableResult
        private func add(_ menu: NSMenu, _ title: String, _ symbol: String?, _ action: @escaping () -> Void) -> NSMenuItem {
            let item = ClosureMenuItem(title: title, action: action)
            if let s = symbol { item.image = NSImage(systemSymbolName: s, accessibilityDescription: nil) }
            menu.addItem(item)
            return item
        }
    }
}

/// NSOutlineView con atajos: Enter = conectar, ⌫ = eliminar, F2 = renombrar.
final class MOSOutlineView: NSOutlineView {
    weak var coordinator: ConnectionsOutline.Coordinator?
    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 36, 76: coordinator?.connectSelected()                     // Return / Enter
        case 51, 117:                                                    // Delete
            if let n = coordinator?.store.selectedNode { coordinator?.store.delete(n) }
        case 120: coordinator?.beginRenameSelected()                     // F2
        default: super.keyDown(with: event)
        }
    }
}

/// Fila con selección en el color de acento de la app (no el del sistema) para mantener una sola paleta.
final class AccentRowView: NSTableRowView {
    override func drawSelection(in dirtyRect: NSRect) {
        guard selectionHighlightStyle != .none else { return }
        let r = bounds.insetBy(dx: 6, dy: 1)
        let color: NSColor = isEmphasized ? Theme.selectionNS : Theme.selectionNS.withAlphaComponent(0.28)
        color.setFill()
        NSBezierPath(roundedRect: r, xRadius: 6, yRadius: 6).fill()
    }
    override var interiorBackgroundStyle: NSView.BackgroundStyle { isSelected && isEmphasized ? .emphasized : .normal }
    override var isEmphasized: Bool { didSet { needsDisplay = true } }
}

final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void
    init(title: String, action: @escaping () -> Void) {
        handler = action
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
    }
    required init(coder: NSCoder) { fatalError() }
    @objc private func fire() { handler() }
}
