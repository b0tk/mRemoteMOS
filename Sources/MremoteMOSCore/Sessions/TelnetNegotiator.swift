import Foundation

/// Negociación Telnet (RFC 854/855/1091/1073) sin estado de red: procesa bytes entrantes y devuelve
/// datos limpios + respuestas IAC. Soporta ECHO, SGA, TTYPE y NAWS (suficiente para Cisco IOS/NX-OS/ASA).
public struct TelnetNegotiator {
    public static let IAC: UInt8 = 255, DONT: UInt8 = 254, DO: UInt8 = 253, WONT: UInt8 = 252, WILL: UInt8 = 251
    public static let SB: UInt8 = 250, SE: UInt8 = 240
    public static let ECHO: UInt8 = 1, SGA: UInt8 = 3, TTYPE: UInt8 = 24, NAWS: UInt8 = 31, BINARY: UInt8 = 0

    enum State { case data, iac, verb(UInt8), sb, sbIac }

    public var terminalType: String
    public private(set) var cols: Int
    public private(set) var rows: Int
    private var state = State.data
    private var sbBuffer: [UInt8] = []
    private var local: [UInt8: UInt8] = [:]   // nuestro WILL/WONT por opción
    private var remote: [UInt8: UInt8] = [:]  // nuestro DO/DONT por opción

    public init(terminalType: String = "XTERM", cols: Int = 80, rows: Int = 24) {
        self.terminalType = terminalType; self.cols = cols; self.rows = rows
    }

    public var remoteEchoes: Bool { remote[Self.ECHO] == Self.DO }

    public mutating func receive(_ bytes: [UInt8]) -> (data: [UInt8], reply: [UInt8]) {
        var data: [UInt8] = []
        var reply: [UInt8] = []
        for b in bytes {
            switch state {
            case .data:
                if b == Self.IAC { state = .iac } else { data.append(b) }
            case .iac:
                switch b {
                case Self.IAC: data.append(255); state = .data
                case Self.DO, Self.DONT, Self.WILL, Self.WONT: state = .verb(b)
                case Self.SB: sbBuffer.removeAll(); state = .sb
                default: state = .data // NOP, GA, AYT…
                }
            case .verb(let v):
                reply += handle(verb: v, option: b)
                state = .data
            case .sb:
                if b == Self.IAC { state = .sbIac } else { sbBuffer.append(b) }
            case .sbIac:
                if b == Self.SE { reply += handleSubnegotiation(sbBuffer); state = .data }
                else if b == Self.IAC { sbBuffer.append(255); state = .sb }
                else { state = .data }
            }
        }
        return (data, reply)
    }

    private mutating func handle(verb: UInt8, option o: UInt8) -> [UInt8] {
        switch verb {
        case Self.DO:
            let supported: Set<UInt8> = [Self.TTYPE, Self.NAWS, Self.SGA, Self.BINARY]
            let want = supported.contains(o) ? Self.WILL : Self.WONT
            guard local[o] != want else { return [] }
            local[o] = want
            var r = [Self.IAC, want, o]
            if o == Self.NAWS && want == Self.WILL { r += Self.naws(cols: cols, rows: rows) }
            return r
        case Self.DONT:
            if local[o] == Self.WILL { local[o] = Self.WONT; return [Self.IAC, Self.WONT, o] }
            local[o] = Self.WONT
            return []
        case Self.WILL:
            let accepted: Set<UInt8> = [Self.ECHO, Self.SGA, Self.BINARY]
            let want = accepted.contains(o) ? Self.DO : Self.DONT
            guard remote[o] != want else { return [] }
            remote[o] = want
            return [Self.IAC, want, o]
        case Self.WONT:
            if remote[o] == Self.DO { remote[o] = Self.DONT; return [Self.IAC, Self.DONT, o] }
            remote[o] = Self.DONT
            return []
        default: return []
        }
    }

    private func handleSubnegotiation(_ sb: [UInt8]) -> [UInt8] {
        guard sb.count >= 2, sb[0] == Self.TTYPE, sb[1] == 1 else { return [] }
        return [Self.IAC, Self.SB, Self.TTYPE, 0] + Array(terminalType.utf8) + [Self.IAC, Self.SE]
    }

    /// Notifica cambio de tamaño; devuelve NAWS si fue negociado.
    public mutating func resize(cols: Int, rows: Int) -> [UInt8] {
        self.cols = cols; self.rows = rows
        return local[Self.NAWS] == Self.WILL ? Self.naws(cols: cols, rows: rows) : []
    }

    public static func naws(cols: Int, rows: Int) -> [UInt8] {
        func be(_ v: Int) -> [UInt8] {
            let c = UInt16(clamping: v)
            return [UInt8(c >> 8), UInt8(c & 0xFF)].flatMap { $0 == 255 ? [255, 255] : [$0] }
        }
        return [IAC, SB, NAWS] + be(cols) + be(rows) + [IAC, SE]
    }

    /// Codifica datos del usuario: duplica IAC y convierte CR aislado en CR NUL (NVT).
    public static func encodeOutgoing(_ bytes: [UInt8]) -> [UInt8] {
        var out: [UInt8] = []
        out.reserveCapacity(bytes.count + 4)
        for (i, b) in bytes.enumerated() {
            if b == 255 { out += [255, 255] }
            else if b == 0x0D {
                out.append(0x0D)
                if i + 1 >= bytes.count || bytes[i + 1] != 0x0A { out.append(0x00) }
            } else { out.append(b) }
        }
        return out
    }
}
