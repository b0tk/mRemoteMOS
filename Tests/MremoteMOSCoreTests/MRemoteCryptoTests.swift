import Testing
import Foundation
@testable import MremoteMOSCore

// Vectores generados con una implementación independiente (Node crypto): scripts/gen_vectors.js
@Suite struct MRemoteCryptoTests {
    let gcmDefaultNotProtected = "AAECAwQFBgcICQoLDA0OD/Dg0MCwoJCAcGBQQDAgEABoqu2iiBO0UA1tq3IZgdj5gFm9BsUH5ZFsR5JUDPH7F5Xo"
    let gcmDefaultCisco = "AAECAwQFBgcICQoLDA0OD/Dg0MCwoJCAcGBQQDAgEABfq/eyrlHIDBGPEQ4C1uB4lOCqw11nN+Q="
    let gcmMasterProtected = "AAECAwQFBgcICQoLDA0OD/Dg0MCwoJCAcGBQQDAgEAAM0dmMgI3jH9tyeHRTwAG4o/m0eiN/3fqzDhx6HC+x"
    let gcmMasterPw = "AAECAwQFBgcICQoLDA0OD/Dg0MCwoJCAcGBQQDAgEAAd19GdpZuXCNd0eGMKCQ4qolyIWINhHKL1zdUf"
    let gcmUnicode = "AAECAwQFBgcICQoLDA0OD/Dg0MCwoJCAcGBQQDAgEABfreqlswGJWrqMuP/xd+C4i1gNx4qM5EbFGvKWmB8="
    let cbcNotProtected = "ESIzRFVmd4iZAKq7zN3u/072v7WghZNYKL6EDS2FudYlQi1z4tL2SXQ+CkNB9s10"
    let cbcPw = "ESIzRFVmd4iZAKq7zN3u/0U0vlWCJsFy5mUS/i+j8NI="
    let cbcMaster = "ESIzRFVmd4iZAKq7zN3u/8rf6N6Hs+tZQcQ0D+VEDyo="

    @Test func gcmDecryptsWithDefaultKey() throws {
        let c = AESGCMCryptor(iterations: 1000)
        #expect(try c.decrypt(gcmDefaultNotProtected, password: "mR3m") == "ThisIsNotProtected")
        #expect(try c.decrypt(gcmDefaultCisco, password: "mR3m") == "cisco123")
        #expect(try c.decrypt(gcmUnicode, password: "mR3m") == "contraseña✓")
    }

    @Test func gcmDecryptsWithMasterPasswordAndIterations() throws {
        let c = AESGCMCryptor(iterations: 10000)
        #expect(try c.decrypt(gcmMasterProtected, password: "S3cr3t!") == "ThisIsProtected")
        #expect(try c.decrypt(gcmMasterPw, password: "S3cr3t!") == "Enable$ecret")
    }

    @Test func gcmWrongPasswordThrows() {
        let c = AESGCMCryptor(iterations: 1000)
        #expect(throws: (any Error).self) { try c.decrypt(gcmDefaultCisco, password: "wrong") }
    }

    @Test func gcmRoundTrip() throws {
        let c = AESGCMCryptor(iterations: 1000)
        let enc = try c.encrypt("Cisco#Pass 2026", password: "mR3m")
        #expect(enc != "Cisco#Pass 2026")
        #expect(try c.decrypt(enc, password: "mR3m") == "Cisco#Pass 2026")
        #expect(try c.encrypt("", password: "mR3m") == "")
        #expect(try c.decrypt("", password: "mR3m") == "")
    }

    @Test func legacyCBCDecrypts() throws {
        let c = LegacyRijndaelCryptor()
        #expect(try c.decrypt(cbcNotProtected, password: "mR3m") == "ThisIsNotProtected")
        #expect(try c.decrypt(cbcPw, password: "mR3m") == "legacyPass")
        #expect(try c.decrypt(cbcMaster, password: "S3cr3t!") == "legacyMaster")
    }

    @Test func legacyRoundTrip() throws {
        let c = LegacyRijndaelCryptor()
        let enc = try c.encrypt("abc", password: "mR3m")
        #expect(try c.decrypt(enc, password: "mR3m") == "abc")
    }

    @Test func protectedCheck() throws {
        #expect(try MRemoteCrypto.verifyProtected(gcmDefaultNotProtected, cryptor: AESGCMCryptor(iterations: 1000), password: MRemoteCrypto.defaultPassword) == .notProtected)
        #expect(try MRemoteCrypto.verifyProtected(gcmMasterProtected, cryptor: AESGCMCryptor(iterations: 10000), password: "S3cr3t!") == .protected)
        #expect(throws: (any Error).self) {
            try MRemoteCrypto.verifyProtected(gcmMasterProtected, cryptor: AESGCMCryptor(iterations: 10000), password: "mR3m")
        }
    }
}
