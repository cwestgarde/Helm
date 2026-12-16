import Foundation
import CryptoKit

/// Builds the ES256 (P-256) JWT App Store Connect requires for authentication.
enum AppStoreJWT {
    static func make(issuerId: String, keyId: String, privateKeyP8: String) throws -> String {
        let key = try P256.Signing.PrivateKey(pemRepresentation: normalizePEM(privateKeyP8))

        let header: [String: Any] = ["alg": "ES256", "kid": keyId, "typ": "JWT"]
        let now = Date()
        let payload: [String: Any] = [
            "iss": issuerId,
            "iat": Int(now.timeIntervalSince1970),
            "exp": Int(now.addingTimeInterval(60 * 18).timeIntervalSince1970), // < 20 min
            "aud": "appstoreconnect-v1"
        ]

        let signingInput = try base64URL(json: header) + "." + base64URL(json: payload)
        let signature = try key.signature(for: Data(signingInput.utf8))
        let sig = base64URLEncode(signature.rawRepresentation)
        return signingInput + "." + sig
    }

    /// CryptoKit needs a proper PEM header/footer; the raw .p8 already has it,
    /// but we defensively re-wrap if a user pasted only the base64 body.
    private static func normalizePEM(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.contains("BEGIN PRIVATE KEY") { return trimmed }
        let body = trimmed.replacingOccurrences(of: "\n", with: "")
        let chunks = stride(from: 0, to: body.count, by: 64).map { start -> String in
            let s = body.index(body.startIndex, offsetBy: start)
            let e = body.index(s, offsetBy: min(64, body.count - start))
            return String(body[s..<e])
        }
        return "-----BEGIN PRIVATE KEY-----\n" + chunks.joined(separator: "\n") + "\n-----END PRIVATE KEY-----"
    }

    private static func base64URL(json object: [String: Any]) throws -> String {
        let data = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
        return base64URLEncode(data)
    }

    private static func base64URLEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
