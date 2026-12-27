import Foundation

enum Kind: String, Codable { case hello, text, voice, location, ptt }

/// One message. It hops phone to phone until `ttl` runs out; `id` stops loops.
/// A private message (to != nil) carries `enc` (sealed bytes); relays can't read it.
struct Packet: Codable, Identifiable, Equatable {
    var id = UUID()
    var from: String
    var to: String?           // nil = everyone nearby (sent in the clear, on purpose)
    var kind: Kind
    var text: String = ""     // used for public text only
    var enc: Data? = nil      // sealed text for a private message
    var pub: Data? = nil      // sender's public key (sent with hello)
    var audio: Data? = nil
    var lat: Double? = nil
    var lon: Double? = nil
    var sent = Date()
    var ttl = 8

    /// The text to show, decrypting a private message if we can.
    func display(myName: String) -> String {
        if kind == .location, let la = lat, let lo = lon { return String(format: "Location: %.5f, %.5f", la, lo) }
        if let e = enc { return Crypto.shared.open(e, from: from) ?? "🔒 Encrypted" }
        return text
    }
}
