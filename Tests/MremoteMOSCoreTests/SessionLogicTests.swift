import Testing
import Foundation
@testable import MremoteMOSCore

func makeNode(_ proto: String = "SSH2", host: String = "10.0.0.1", user: String = "admin", pw: String = "a b$c") -> ConnectionNode {
    let n = ConnectionNode(kind: .connection, name: "SW1")
    n.setValue("Protocol", proto); n.setValue("Hostname", host)
    n.setValue("Username", user); n.setValue("Password", pw); n.setValue("Domain", "CORP")
    n.setValue("Port", "22"); n.setValue("Description", "core sw"); n.setValue("MacAddress", "aa:bb")
    return n
}

@Suite struct ExternalToolTests {
    @Test func substitutesVariables() {
        let n = makeNode()
        let p = ExternalToolArgumentParser(node: n, environment: ["HOME": "/Users/x"])
        #expect(p.parse("%HOSTNAME%:%PORT%") == "10.0.0.1:22")
        #expect(p.parse("-l %username% %Name%") == "-l admin SW1")
        #expect(p.parse("%PASSWORD%") == "'a b$c'")
        #expect(p.parse("%-PASSWORD%") == "a b\\$c")
        #expect(p.parse("%!PASSWORD%") == "a b$c")
        #expect(p.parse("%DOMAIN%\\%USERNAME%") == "CORP\\admin")
        #expect(p.parse("%MACADDRESS% %DESCRIPTION%") == "aa:bb 'core sw'")
        #expect(p.parse("%HOME%/x %UNKNOWN% 100%") == "/Users/x/x %UNKNOWN% 100%")
        #expect(p.parse("%PROTOCOL%") == "SSH2")
    }

    @Test func extAppsXMLRoundTrip() throws {
        let tools = [ExternalTool(displayName: "Ping", fileName: "/sbin/ping", arguments: "-c 4 %HOSTNAME%", waitForExit: true, showOnToolbar: true),
                     ExternalTool(displayName: "Trace & \"route\"", fileName: "/usr/sbin/traceroute", arguments: "%HOSTNAME%")]
        let data = ExternalToolsStore.serialize(tools)
        let back = try ExternalToolsStore.parse(data)
        #expect(back == tools)
        let win = Data(#"<?xml version="1.0"?><Apps><App DisplayName="PuTTY" FileName="putty.exe" Arguments="-ssh %HostName%" WorkingDir="" WaitForExit="False" TryToIntegrate="True" RunElevated="False" ShowOnToolbar="True" /></Apps>"#.utf8)
        let w = try ExternalToolsStore.parse(win)
        #expect(w.first?.displayName == "PuTTY")
        #expect(w.first?.tryIntegrate == true)
    }
}

@Suite struct SSHCommandBuilderTests {
    let caps = SSHCapabilities(kex: ["curve25519-sha256", "diffie-hellman-group1-sha1", "diffie-hellman-group14-sha1", "diffie-hellman-group-exchange-sha1"],
                               ciphers: ["aes128-ctr", "aes128-cbc", "aes256-cbc", "3des-cbc"],
                               keys: ["ssh-ed25519", "ssh-rsa"], macs: ["hmac-sha2-256", "hmac-sha1", "hmac-md5"])

    @Test func basicArgs() {
        let n = makeNode()
        let a = SSHCommandBuilder.arguments(for: n, capabilities: caps)
        #expect(a.contains("-p") && a[a.firstIndex(of: "-p")! + 1] == "22")
        #expect(a[a.firstIndex(of: "-l")! + 1] == "admin")
        #expect(a.contains("StrictHostKeyChecking=accept-new"))
        #expect(a.contains("ServerAliveInterval=30"))
        #expect(a.last == "10.0.0.1")
        #expect(!a.contains { $0.hasPrefix("KexAlgorithms") })
        #expect(!a.joined().contains("a b$c"))   // la contraseña jamás va en argv
    }

    @Test func ciscoLegacyFiltersUnsupported() {
        let n = makeNode(); n.setValue("NMCiscoLegacy", "true")
        let a = SSHCommandBuilder.arguments(for: n, capabilities: caps)
        #expect(a.contains("KexAlgorithms=+diffie-hellman-group1-sha1,diffie-hellman-group14-sha1,diffie-hellman-group-exchange-sha1"))
        #expect(a.contains("HostKeyAlgorithms=+ssh-rsa"))            // ssh-dss no soportado -> filtrado
        #expect(a.contains("PubkeyAcceptedAlgorithms=+ssh-rsa"))
        #expect(a.contains("Ciphers=+aes128-cbc,aes256-cbc,3des-cbc"))
        #expect(a.contains("MACs=+hmac-sha1,hmac-md5"))
        #expect(a.last == "10.0.0.1")
    }

    @Test func globalLegacyAndExtraOptions() {
        let n = makeNode(); n.setValue("SSHOptions", "-L 8080:localhost:80 -o \"ProxyJump=jump host\""); n.setValue("Username", "")
        let a = SSHCommandBuilder.arguments(for: n, capabilities: caps, forceCiscoLegacy: true)
        #expect(a.contains { $0.hasPrefix("KexAlgorithms=+") })
        #expect(!a.contains("-l"))
        #expect(a.contains("8080:localhost:80"))
        #expect(a.contains("ProxyJump=jump host"))
        #expect(a.last == "10.0.0.1")
    }

    @Test func parseCapabilities() {
        let c = SSHCapabilities.parse(kex: "a\nb\n", ciphers: "c\n", keys: "", macs: "m")
        #expect(c.kex == ["a", "b"] && c.ciphers == ["c"] && c.keys.isEmpty && c.macs == ["m"])
    }

    @Test func tokenizer() {
        #expect(ShellWords.split("a 'b c' \"d e\" f\\ g") == ["a", "b c", "d e", "f g"])
    }
}

@Suite struct TelnetNegotiatorTests {
    @Test func negotiatesAndStripsIAC() {
        var t = TelnetNegotiator(terminalType: "XTERM", cols: 80, rows: 24)
        let r = t.receive([255, 253, 24, 255, 251, 1, 104, 105, 255, 255])
        #expect(r.data == [104, 105, 255])
        #expect(r.reply == [255, 251, 24, 255, 253, 1])
    }

    @Test func splitAcrossChunksAndSubnegotiation() {
        var t = TelnetNegotiator(terminalType: "XTERM", cols: 80, rows: 24)
        _ = t.receive([255])
        let r1 = t.receive([253, 31])                 // DO NAWS
        #expect(r1.reply == [255, 251, 31, 255, 250, 31, 0, 80, 0, 24, 255, 240])
        let r2 = t.receive([255, 250, 24, 1, 255, 240]) // SB TTYPE SEND SE
        #expect(r2.reply == [255, 250, 24, 0] + Array("XTERM".utf8) + [255, 240])
        let r3 = t.receive([255, 253, 99])            // DO desconocido -> WONT
        #expect(r3.reply == [255, 252, 99])
        let r4 = t.receive([255, 253, 99])            // sin bucles: no repite
        #expect(r4.reply.isEmpty)
    }

    @Test func outgoingEncoding() {
        #expect(TelnetNegotiator.encodeOutgoing([0x61, 0xFF, 0x0D]) == [0x61, 0xFF, 0xFF, 0x0D, 0x00])
        #expect(TelnetNegotiator.naws(cols: 255, rows: 50) == [255, 250, 31, 0, 255, 255, 0, 50, 255, 240])
    }
}

@Suite struct AutoLoginTests {
    @Test func sendsCredentialsOnceThenOpeningCommands() {
        var d = AutoLoginDetector(username: "admin", password: "pw", openingCommands: ["terminal length 0", "show version"])
        #expect(d.feed("\r\nUser Access Verification\r\n\r\nUsername: ") == ["admin\r"])
        #expect(d.feed("\r\nPassword: ") == ["pw\r"])
        #expect(d.feed("\r\nPassword: ") == [])          // nunca reintenta
        #expect(d.feed("\r\n\u{1B}[0mSW1#") == ["terminal length 0\r", "show version\r"])
        #expect(d.feed("SW1#") == [])
    }

    @Test func sshPasswordPromptWithoutUsername() {
        var d = AutoLoginDetector(username: "admin", password: "pw", openingCommands: [])
        #expect(d.feed("admin@10.0.0.1's password: ") == ["pw\r"])
    }

    @Test func noCredentialsNoAction() {
        var d = AutoLoginDetector(username: "", password: "", openingCommands: [])
        #expect(d.feed("Username: ") == [])
        #expect(d.feed("Password: ") == [])
    }
}

@Suite struct RDPAndImportTests {
    @Test func rdpFile() {
        let n = makeNode("RDP", host: "jump.corp", user: "jdoe", pw: "x")
        n.setValue("Port", "3390"); n.setValue("Resolution", "Res1920x1080"); n.setValue("Colors", "Colors32Bit")
        n.setValue("RedirectClipboard", "true"); n.setValue("RedirectSound", "BringToThisComputer")
        let s = RDPFileBuilder.rdpFile(for: n)
        #expect(s.contains("full address:s:jump.corp:3390"))
        #expect(s.contains("username:s:CORP\\jdoe"))
        #expect(s.contains("desktopwidth:i:1920") && s.contains("desktopheight:i:1080"))
        #expect(s.contains("session bpp:i:32"))
        #expect(s.contains("redirectclipboard:i:1"))
        #expect(s.contains("audiomode:i:0"))
        #expect(!s.contains("x\n") && !s.contains("password"))
        let args = RDPFileBuilder.freeRDPArguments(for: n)
        #expect(args.contains("/v:jump.corp:3390") && args.contains("/u:jdoe") && args.contains("/d:CORP") && args.contains("/size:1920x1080"))
    }

    @Test func csvRoundTrip() throws {
        let r = try ConfConsParser.parse(data: fixture("gcm_default"))
        let csv = CSVConnections.export(r.tree, includePasswords: true)
        let t = try CSVConnections.import(csv)
        #expect(t.allConnections.count == 4)
        let sw = try #require(t.find(name: "SW-CORE-01"))
        #expect(sw.path == ["Cisco Core", "SW-CORE-01"])
        #expect(sw.hostname == "10.10.0.1")
        #expect(sw.username == "netadmin")
    }

    @Test func sshConfigImport() {
        let cfg = """
        Host *
          ServerAliveInterval 30
        Host core-sw
          HostName 10.1.1.1
          User netops
          Port 2222
        Host lab1 lab2
          User root
        """
        let nodes = SSHConfigImporter.parse(cfg)
        #expect(nodes.map(\.name) == ["core-sw", "lab1", "lab2"])
        #expect(nodes[0].hostname == "10.1.1.1" && nodes[0].port == 2222 && nodes[0].username == "netops" && nodes[0].protocolType == .ssh2)
        #expect(nodes[1].hostname == "lab1")
    }

    @Test func redactor() {
        #expect(Redactor.redact("login admin pw=Secr3t! ok", secrets: ["Secr3t!", ""]) == "login admin pw=•••••• ok")
    }
}
