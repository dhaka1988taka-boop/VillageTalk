import Foundation
import CryptoKit

/// End-to-end encryption for private messages.
/// Each phone has a long-term Curve25519 identity key. For a private message,
/// we derive a shared secret with the recipient's public key and seal the text
/// with AES-GCM. A phone that only relays the message carries sealed bytes it
/// cannot open. "Everyone nearby" messages are sent in the clear on purpose.
final class Crypto {
    static let shared = Crypto()
    private let priv: Curve25519.KeyAgreement.PrivateKey
    private(set) var peerKeys: [String: Curve25519.KeyAgreement.PublicKey] = [:]   // name -> public key
    private let store = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("id.key")

    init() {
        if let d = try? Data(contentsOf: store), let k = try? Curve25519.KeyAgreement.PrivateKey(rawRepresentation: d) {
            priv = k
        } else {
            priv = Curve25519.KeyAgreement.PrivateKey()
            try? priv.rawRepresentation.write(to: store)
        }
    }

    var myPublicKey: Data { priv.publicKey.rawRepresentation }

    func remember(name: String, pub: Data) {
        if let k = try? Curve25519.KeyAgreement.PublicKey(rawRepresentation: pub) { peerKeys[name] = k }
    }
    func knows(_ name: String) -> Bool { peerKeys[name] != nil }

    private func symKey(for pub: Curve25519.KeyAgreement.PublicKey) -> SymmetricKey? {
        guard let secret = try? priv.sharedSecretFromKeyAgreement(with: pub) else { return nil }
        return secret.hkdfDerivedSymmetricKey(using: SHA256.self, salt: Data("villagetalk".utf8), sharedInfo: Data(), outputByteCount: 32)
    }

    /// Seal text for one named recipient. Returns nil if we don't have their key yet.
    func seal(_ text: String, to name: String) -> Data? {
        guard let pub = peerKeys[name], let key = symKey(for: pub),
              let box = try? AES.GCM.seal(Data(text.utf8), using: key) else { return nil }
        return box.combined
    }

    /// Open a sealed message from a named sender.
    func open(_ data: Data, from name: String) -> String? {
        guard let pub = peerKeys[name], let key = symKey(for: pub),
              let box = try? AES.GCM.SealedBox(combined: data),
              let clear = try? AES.GCM.open(box, using: key) else { return nil }
        return String(data: clear, encoding: .utf8)
    }
}
