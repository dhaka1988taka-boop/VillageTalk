import Foundation
import MultipeerConnectivity

/// Phone-to-phone network over Bluetooth + Wi-Fi (no internet, no SIM).
/// Each phone passes on messages it hasn't seen, so a message hops across a group.
/// Private messages are end-to-end encrypted (see Crypto); relays carry sealed bytes.
final class Mesh: NSObject, ObservableObject {
    static let service = "vtalk"
    @Published var messages: [Packet] = []
    @Published var peers: [String] = []
    @Published var lastPTT: Packet?
    let myName: String
    private let me: MCPeerID
    private let session: MCSession
    private let advertiser: MCNearbyServiceAdvertiser
    private let browser: MCNearbyServiceBrowser
    private var seen = Set<UUID>()
    private let store = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("messages.json")

    init(name: String) {
        myName = name
        me = MCPeerID(displayName: String(name.prefix(60)))
        session = MCSession(peer: me, securityIdentity: nil, encryptionPreference: .required)
        advertiser = MCNearbyServiceAdvertiser(peer: me, discoveryInfo: nil, serviceType: Mesh.service)
        browser = MCNearbyServiceBrowser(peer: me, serviceType: Mesh.service)
        super.init()
        session.delegate = self; advertiser.delegate = self; browser.delegate = self
        if let d = try? Data(contentsOf: store), let m = try? JSONDecoder().decode([Packet].self, from: d) {
            messages = m; seen = Set(m.map { $0.id })
        }
    }

    func start() { advertiser.startAdvertisingPeer(); browser.startBrowsingForPeers() }
    func stop() { advertiser.stopAdvertisingPeer(); browser.stopBrowsingForPeers() }

    /// Send a chat message. If `to` is set and we hold their key, it is sealed end-to-end.
    func send(text: String? = nil, to: String? = nil, kind: Kind = .text, audio: Data? = nil, lat: Double? = nil, lon: Double? = nil) {
        var p = Packet(from: myName, to: to, kind: kind, audio: audio, lat: lat, lon: lon)
        if let t = text {
            if let to, let sealed = Crypto.shared.seal(t, to: to) { p.enc = sealed } else { p.text = t }
        }
        seen.insert(p.id)
        if kind != .ptt { add(p) }
        forward(p, except: nil)
    }

    private func hello(to peers: [MCPeerID]) {
        var p = Packet(from: myName, kind: .hello, ttl: 1); p.pub = Crypto.shared.myPublicKey
        if let data = try? JSONEncoder().encode(p) { try? session.send(data, toPeers: peers, with: .reliable) }
    }

    private func forward(_ p: Packet, except: MCPeerID?) {
        guard p.ttl > 0 else { return }
        let targets = session.connectedPeers.filter { $0 != except }
        guard !targets.isEmpty, let data = try? JSONEncoder().encode(p) else { return }
        try? session.send(data, toPeers: targets, with: .reliable)
    }

    private func add(_ p: Packet) {
        messages.append(p)
        if messages.count > 800 { messages.removeFirst(messages.count - 800) }
        if let d = try? JSONEncoder().encode(messages) { try? d.write(to: store) }
    }

    private func refreshPeers() {
        let names = session.connectedPeers.map { $0.displayName }
        DispatchQueue.main.async { self.peers = names }
    }
}

extension Mesh: MCSessionDelegate {
    func session(_ s: MCSession, peer: MCPeerID, didChange state: MCSessionState) {
        refreshPeers()
        if state == .connected { hello(to: [peer]) }   // trade public keys on connect
    }
    func session(_ s: MCSession, didReceive data: Data, fromPeer peer: MCPeerID) {
        guard var p = try? JSONDecoder().decode(Packet.self, from: data) else { return }
        DispatchQueue.main.async {
            if p.kind == .hello { if let pub = p.pub { Crypto.shared.remember(name: p.from, pub: pub) }; return }
            guard !self.seen.contains(p.id) else { return }
            self.seen.insert(p.id)
            let forMe = p.to == nil || p.to == self.myName
            if forMe { if p.kind == .ptt { self.lastPTT = p } else { self.add(p) } }
            if p.to != self.myName { p.ttl -= 1; self.forward(p, except: peer) }   // relay onward
        }
    }
    func session(_ s: MCSession, didReceive stream: InputStream, withName: String, fromPeer: MCPeerID) {}
    func session(_ s: MCSession, didStartReceivingResourceWithName: String, fromPeer: MCPeerID, with: Progress) {}
    func session(_ s: MCSession, didFinishReceivingResourceWithName: String, fromPeer: MCPeerID, at: URL?, withError: Error?) {}
}

extension Mesh: MCNearbyServiceAdvertiserDelegate, MCNearbyServiceBrowserDelegate {
    func advertiser(_ a: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peer: MCPeerID, withContext: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        invitationHandler(true, session)
    }
    func browser(_ b: MCNearbyServiceBrowser, foundPeer peer: MCPeerID, withDiscoveryInfo: [String: String]?) {
        if me.displayName < peer.displayName || (me.displayName == peer.displayName && me.hash < peer.hash) {
            b.invitePeer(peer, to: session, withContext: nil, timeout: 20)
        }
    }
    func browser(_ b: MCNearbyServiceBrowser, lostPeer peer: MCPeerID) { refreshPeers() }
}
