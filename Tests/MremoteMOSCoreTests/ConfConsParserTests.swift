import Testing
import Foundation
@testable import MremoteMOSCore

func fixture(_ name: String) throws -> Data {
    let url = try #require(Bundle.module.url(forResource: name, withExtension: "xml", subdirectory: "Fixtures"))
    return try Data(contentsOf: url)
}

@Suite struct ConfConsParserTests {
    func checkStandardTree(_ r: ConfConsParseResult) throws {
        let t = r.tree
        #expect(t.root.children.count == 3)
        let core = try #require(t.find(id: "f-core"))
        #expect(core.kind == .container)
        #expect(core.name == "Cisco Core")
        #expect(core.expanded == true)
        #expect(core.rawValue("Password") == "Cisc0Core!")

        let sw = try #require(t.find(id: "c-sw1"))
        #expect(sw.parent === core)
        #expect(sw.hostname == "10.10.0.1")
        #expect(sw.protocolType == .ssh2)
        #expect(sw.port == 22)
        #expect(sw.isInherited("Username"))
        #expect(sw.username == "netadmin")          // heredado
        #expect(sw.password == "Cisc0Core!")        // heredado y descifrado
        #expect(sw.value("UserField") == "rack-A1")
        #expect(sw.value("Description") == "Catalyst 9500")
        #expect(sw.extraAttributes["SomeFutureAttribute"] == "keepme")

        let r2811 = try #require(t.find(id: "c-r2811"))
        #expect(r2811.protocolType == .telnet)
        #expect(r2811.username == "netadmin")       // herencia anidada 2 niveles
        #expect(r2811.value("Panel") == "Lab")      // hereda Panel de la carpeta
        #expect(r2811.path.joined(separator: "/") == "Cisco Core/Lab Legacy/R-2811")

        let rdp = try #require(t.find(id: "c-rdp"))
        #expect(rdp.password == "Rdp pass ñ")
        #expect(rdp.domain == "CORP")
        #expect(rdp.value("Resolution") == "Res1920x1080")
        #expect(rdp.value("RedirectClipboard") == "true")
        #expect(t.allConnections.count == 4)
    }

    @Test func parsesGCMDefaultKey() throws {
        let r = try ConfConsParser.parse(data: fixture("gcm_default"))
        #expect(r.info.confVersion == 2.6)
        #expect(r.info.isProtected == false)
        #expect(r.masterPassword == nil)
        try checkStandardTree(r)
    }

    @Test func masterPasswordRequired() throws {
        let data = try fixture("gcm_master")
        #expect(throws: ConfConsError.passwordRequired) { try ConfConsParser.parse(data: data) }
        #expect(throws: ConfConsError.wrongPassword) { try ConfConsParser.parse(data: data, password: "nope") }
        let r = try ConfConsParser.parse(data: data, password: "S3cr3t!")
        #expect(r.info.isProtected)
        #expect(r.info.kdfIterations == 10000)
        #expect(r.masterPassword == "S3cr3t!")
        try checkStandardTree(r)
    }

    @Test func parsesLegacy25() throws {
        let r = try ConfConsParser.parse(data: fixture("legacy_25"))
        #expect(r.info.confVersion == 2.5)
        try checkStandardTree(r)
    }

    @Test func parsesFullFileEncryption() throws {
        let r = try ConfConsParser.parse(data: fixture("gcm_fullfile"))
        #expect(r.info.fullFileEncryption)
        try checkStandardTree(r)
    }

    @Test func invalidXMLThrows() {
        #expect(throws: (any Error).self) { try ConfConsParser.parse(data: Data("<nope".utf8)) }
    }

    @Test func roundTripDefault() throws {
        let r = try ConfConsParser.parse(data: fixture("gcm_default"))
        let out = try ConfConsSerializer.serialize(r.tree, options: .init())
        let xml = String(decoding: out, as: UTF8.self)
        #expect(xml.contains("mrng:Connections"))
        #expect(xml.contains("EncryptionEngine=\"AES\""))
        #expect(!xml.contains("Cisc0Core!"))   // nunca en claro
        let r2 = try ConfConsParser.parse(data: out)
        try checkStandardTree(r2)
    }

    @Test func roundTripMasterAndFullFile() throws {
        let r = try ConfConsParser.parse(data: fixture("legacy_25"))
        let out = try ConfConsSerializer.serialize(r.tree, options: .init(masterPassword: "N3w!", kdfIterations: 5000, fullFileEncryption: true))
        #expect(throws: ConfConsError.passwordRequired) { try ConfConsParser.parse(data: out) }
        let r2 = try ConfConsParser.parse(data: out, password: "N3w!")
        #expect(r2.info.fullFileEncryption)
        #expect(r2.info.kdfIterations == 5000)
        try checkStandardTree(r2)
    }
}

@Suite struct ConnectionTreeTests {
    func sample() -> ConnectionTree {
        let t = ConnectionTree()
        let f = ConnectionNode(kind: .container, name: "Folder")
        f.setValue("Username", "admin"); f.setValue("Protocol", "SSH2")
        t.root.addChild(f)
        let a = ConnectionNode(kind: .connection, name: "B-switch"); a.setValue("Hostname", "10.0.0.2")
        let b = ConnectionNode(kind: .connection, name: "A-router"); b.setValue("Hostname", "10.0.0.1")
        f.addChild(a); f.addChild(b)
        return t
    }

    @Test func defaultsAndRootInheritance() {
        let n = ConnectionNode(kind: .connection, name: "x")
        #expect(n.protocolType == .rdp)
        #expect(n.port == 3389)
        #expect(n.value("PuttySession") == "Default Settings")
        let t = ConnectionTree(); t.root.addChild(n)
        n.setInherit("Username", true)
        #expect(n.username == "")   // heredar de la raíz = valor por defecto
        n.setValue("Protocol", "Telnet")
        #expect(n.port == 23)        // puerto por defecto del protocolo si no hay puerto
    }

    @Test func inheritAll() {
        let t = sample()
        let f = t.root.children[0]
        let a = f.children[0]
        #expect(a.username == "")
        a.setInheritAll(true)
        #expect(a.username == "admin")
        #expect(a.protocolType == .ssh2)
        #expect(a.isInherited("Hostname") == false) // Hostname/Name no son heredables
        #expect(a.hostname == "10.0.0.2")
    }

    @Test func sortFilterMoveDuplicate() throws {
        let t = sample()
        let f = t.root.children[0]
        t.sort(f, ascending: true, recursive: true)
        #expect(f.children.map(\.name) == ["A-router", "B-switch"])
        #expect(t.filter("10.0.0.2").map(\.name) == ["B-switch"])
        #expect(t.filter("router").map(\.name) == ["A-router"])
        let a = f.children[0]
        try t.move(a, into: t.root, at: 0)
        #expect(t.root.children.first === a)
        #expect(a.parent === t.root)
        #expect(throws: ConnectionTreeError.self) { try t.move(f, into: f, at: 0) }
        let d = t.duplicate(a)
        #expect(d.id != a.id)
        #expect(d.name == a.name)
        #expect(d.hostname == a.hostname)
        #expect(t.root.children.count == 3)
        t.moveUp(d); #expect(t.root.children.firstIndex(where: { $0 === d }) == 0)
        t.moveDown(d); #expect(t.root.children.firstIndex(where: { $0 === d }) == 1)
        t.remove(d)
        #expect(t.find(id: d.id) == nil)
    }
}

@Suite struct InteropExportTests {
    /// Escribe un export con contraseña maestra para verificación cruzada con scripts/verify_export.js (Node).
    @Test func writesInteropSample() throws {
        let r = try ConfConsParser.parse(data: fixture("gcm_default"))
        let out = try ConfConsSerializer.serialize(r.tree, options: .init(masterPassword: "Wind0ws!", kdfIterations: 10000))
        try out.write(to: URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("mremotemos_interop.xml"))
    }
}
