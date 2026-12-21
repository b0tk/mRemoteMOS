import Foundation
import CryptoKit
import CommonCrypto

/// Errores de criptografía compatibles con mRemoteNG.
public enum MRemoteCryptoError: Error, LocalizedError, Equatable {
    case invalidBase64
    case payloadTooShort
    case authenticationFailed
    case keyDerivationFailed
    case cipherFailed(Int32)
    case unsupportedEngine(String)

    public var errorDescription: String? {
        switch self {
        case .invalidBase64: return "El valor cifrado no es Base64 válido."
        case .payloadTooShort: return "El valor cifrado es demasiado corto."
        case .authenticationFailed: return "Contraseña incorrecta o datos corruptos (fallo de autenticación)."
        case .keyDerivationFailed: return "Falló la derivación de clave PBKDF2."
        case .cipherFailed(let s): return "Falló el cifrado/descifrado (CommonCrypto \(s))."
        case .unsupportedEngine(let e): return "Motor de cifrado no soportado: \(e)."
        }
    }
}

/// Interfaz común de los proveedores criptográficos de mRemoteNG.
public protocol MRemoteCryptor: Sendable {
    func encrypt(_ plain: String, password: String) throws -> String
    func decrypt(_ cipher: String, password: String) throws -> String
}

public enum MRemoteCrypto {
    /// Clave por defecto de mRemoteNG cuando no hay contraseña maestra.
    public static let defaultPassword = "mR3m"
    public static let protectedMarker = "ThisIsProtected"
    public static let notProtectedMarker = "ThisIsNotProtected"

    public enum ProtectionState: Equatable { case protected, notProtected }

    /// Verifica el atributo `Protected` del nodo raíz. Lanza error si la contraseña no es válida.
    public static func verifyProtected(_ value: String, cryptor: MRemoteCryptor, password: String) throws -> ProtectionState {
        let plain = try cryptor.decrypt(value, password: password)
        switch plain {
        case protectedMarker: return .protected
        case notProtectedMarker: return .notProtected
        default: throw MRemoteCryptoError.authenticationFailed
        }
    }

    /// Crea el cryptor adecuado según los atributos del archivo.
    public static func cryptor(engine: String?, mode: String?, iterations: Int?, confVersion: Double) throws -> MRemoteCryptor {
        if confVersion < 2.6 && (engine == nil || engine?.isEmpty == true) {
            return LegacyRijndaelCryptor()
        }
        let eng = (engine ?? "AES").uppercased()
        let mod = (mode ?? "GCM").uppercased()
        guard eng == "AES" else { throw MRemoteCryptoError.unsupportedEngine("\(engine ?? "")/\(mode ?? "")") }
        switch mod {
        case "GCM": return AESGCMCryptor(iterations: iterations ?? 1000)
        default: throw MRemoteCryptoError.unsupportedEngine("AES/\(mod)")
        }
    }

    // MARK: helpers
    static func randomBytes(_ n: Int) -> Data {
        var d = Data(count: n)
        let st = d.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, n, $0.baseAddress!) }
        precondition(st == errSecSuccess)
        return d
    }

    /// BouncyCastle `Pkcs5PasswordToBytes`: byte bajo de cada carácter UTF-16.
    static func pkcs5PasswordBytes(_ password: String) -> [UInt8] {
        password.utf16.map { UInt8(truncatingIfNeeded: $0) }
    }

    static func pbkdf2SHA1(password: [UInt8], salt: Data, iterations: Int, keyLength: Int) throws -> Data {
        var key = [UInt8](repeating: 0, count: keyLength)
        let pw: [Int8] = password.isEmpty ? [0] : password.map { Int8(bitPattern: $0) }
        let saltBytes = [UInt8](salt)
        let status = CCKeyDerivationPBKDF(
            CCPBKDFAlgorithm(kCCPBKDF2), pw, password.count,
            saltBytes, saltBytes.count,
            CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA1), UInt32(iterations),
            &key, keyLength)
        guard status == kCCSuccess else { throw MRemoteCryptoError.keyDerivationFailed }
        return Data(key)
    }
}

/// Proveedor moderno de mRemoteNG (≥ 1.76, ConfVersion ≥ 2.6): AES-256-GCM + PBKDF2-HMAC-SHA1.
/// Formato: Base64( salt[16] | nonce[16] | ciphertext | tag[16] ), AAD = salt.
public struct AESGCMCryptor: MRemoteCryptor {
    public let iterations: Int
    public static let saltSize = 16
    public static let nonceSize = 16
    public static let tagSize = 16
    public static let keySize = 32

    public init(iterations: Int = 1000) { self.iterations = max(1000, iterations) }

    public func encrypt(_ plain: String, password: String) throws -> String {
        if plain.isEmpty { return "" }
        let salt = MRemoteCrypto.randomBytes(Self.saltSize)
        let nonce = MRemoteCrypto.randomBytes(Self.nonceSize)
        return try encrypt(plain, password: password, salt: salt, nonce: nonce)
    }

    func encrypt(_ plain: String, password: String, salt: Data, nonce: Data) throws -> String {
        let keyData = try MRemoteCrypto.pbkdf2SHA1(password: MRemoteCrypto.pkcs5PasswordBytes(password), salt: salt, iterations: iterations, keyLength: Self.keySize)
        let box = try AES.GCM.seal(Data(plain.utf8), using: SymmetricKey(data: keyData), nonce: AES.GCM.Nonce(data: nonce), authenticating: salt)
        var out = Data()
        out.append(salt); out.append(nonce); out.append(box.ciphertext); out.append(box.tag)
        return out.base64EncodedString()
    }

    public func decrypt(_ cipher: String, password: String) throws -> String {
        let trimmed = cipher.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "" }
        guard let data = Data(base64Encoded: trimmed) else { throw MRemoteCryptoError.invalidBase64 }
        guard data.count >= Self.saltSize + Self.nonceSize + Self.tagSize else { throw MRemoteCryptoError.payloadTooShort }
        let bytes = [UInt8](data)
        let salt = Data(bytes[0..<Self.saltSize])
        let nonce = Data(bytes[Self.saltSize..<(Self.saltSize + Self.nonceSize)])
        let body = bytes[(Self.saltSize + Self.nonceSize)...]
        let ct = Data(body.dropLast(Self.tagSize))
        let tag = Data(body.suffix(Self.tagSize))
        let keyData = try MRemoteCrypto.pbkdf2SHA1(password: MRemoteCrypto.pkcs5PasswordBytes(password), salt: salt, iterations: iterations, keyLength: Self.keySize)
        do {
            let box = try AES.GCM.SealedBox(nonce: AES.GCM.Nonce(data: nonce), ciphertext: ct, tag: tag)
            let plain = try AES.GCM.open(box, using: SymmetricKey(data: keyData), authenticating: salt)
            guard let s = String(data: plain, encoding: .utf8) else { throw MRemoteCryptoError.authenticationFailed }
            return s
        } catch let e as MRemoteCryptoError { throw e } catch {
            throw MRemoteCryptoError.authenticationFailed
        }
    }
}

/// Proveedor legacy (mRemoteNG < 1.76 / ConfVersion ≤ 2.5): Rijndael AES-128-CBC, clave = MD5(password).
/// Formato: Base64( iv[16] | ciphertext PKCS7 ).
public struct LegacyRijndaelCryptor: MRemoteCryptor {
    public init() {}

    public func encrypt(_ plain: String, password: String) throws -> String {
        if plain.isEmpty || password.isEmpty { return plain }
        let iv = MRemoteCrypto.randomBytes(16)
        let ct = try Self.crypt(CCOperation(kCCEncrypt), data: Data(plain.utf8), key: Self.key(password), iv: iv)
        return (iv + ct).base64EncodedString()
    }

    public func decrypt(_ cipher: String, password: String) throws -> String {
        let trimmed = cipher.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "" }
        guard let data = Data(base64Encoded: trimmed) else { throw MRemoteCryptoError.invalidBase64 }
        guard data.count >= 32, data.count % 16 == 0 else { throw MRemoteCryptoError.payloadTooShort }
        let iv = data.prefix(16)
        let pt = try Self.crypt(CCOperation(kCCDecrypt), data: data.dropFirst(16), key: Self.key(password), iv: Data(iv))
        guard let s = String(data: pt, encoding: .utf8) else { throw MRemoteCryptoError.authenticationFailed }
        return s
    }

    static func key(_ password: String) -> Data { Data(Insecure.MD5.hash(data: Data(password.utf8))) }

    static func crypt(_ op: CCOperation, data: Data, key: Data, iv: Data) throws -> Data {
        let input = Data(data)
        var out = Data(count: input.count + kCCBlockSizeAES128)
        var moved = 0
        let outCap = out.count
        let st = out.withUnsafeMutableBytes { o in
            input.withUnsafeBytes { i in
                key.withUnsafeBytes { k in
                    iv.withUnsafeBytes { v in
                        CCCrypt(op, CCAlgorithm(kCCAlgorithmAES), CCOptions(kCCOptionPKCS7Padding),
                                k.baseAddress, key.count, v.baseAddress,
                                i.baseAddress, input.count, o.baseAddress, outCap, &moved)
                    }
                }
            }
        }
        guard st == kCCSuccess else {
            if op == CCOperation(kCCDecrypt) { throw MRemoteCryptoError.authenticationFailed }
            throw MRemoteCryptoError.cipherFailed(st)
        }
        out.count = moved
        return out
    }
}
