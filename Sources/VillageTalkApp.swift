import SwiftUI

@main
struct VillageTalkApp: App {
    @AppStorage("myName") private var myName = ""
    init() { let a = UINavigationBarAppearance(); a.configureWithTransparentBackground()
        UINavigationBar.appearance().standardAppearance = a; UINavigationBar.appearance().scrollEdgeAppearance = a }
    var body: some Scene {
        WindowGroup {
            Group {
                if myName.isEmpty { Onboard(myName: $myName) }
                else { Home(mesh: Mesh(name: myName)) }
            }
            .preferredColorScheme(.dark)
            .tint(Palette.accent)
        }
    }
}

// MARK: - Onboarding

struct Onboard: View {
    @Binding var myName: String
    @State private var typed = ""
    @State private var glow = false
    var body: some View {
        ZStack {
            Backdrop()
            VStack(spacing: 28) {
                Spacer()
                ZStack {
                    Circle().fill(Palette.accent.opacity(0.14)).frame(width: 150, height: 150).blur(radius: 18).scaleEffect(glow ? 1.15 : 0.9)
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.system(size: 58, weight: .regular)).foregroundStyle(Palette.accent2)
                }
                .animation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true), value: glow)
                VStack(spacing: 10) {
                    Text("Village Talk").font(.display(40)).foregroundStyle(Palette.text)
                    Text("Talk and message the people around you —\nno internet, no SIM, nothing to pay.")
                        .font(.callout).foregroundStyle(Palette.dim).multilineTextAlignment(.center).lineSpacing(3)
                }
                VStack(spacing: 14) {
                    TextField("", text: $typed, prompt: Text("Your name").foregroundColor(Palette.dim))
                        .font(.display(19)).foregroundStyle(Palette.text).multilineTextAlignment(.center)
                        .padding(.vertical, 16)
                        .background(Palette.surface, in: Capsule())
                        .overlay(Capsule().stroke(Palette.hairline, lineWidth: 1))
                    Button { withAnimation { myName = typed.trimmingCharacters(in: .whitespaces) } } label: {
                        Text("Enter").font(.display(18)).frame(maxWidth: .infinity).padding(.vertical, 16)
                    }
                    .background(typed.trimmingCharacters(in: .whitespaces).isEmpty ? AnyShapeStyle(Palette.elevated) : AnyShapeStyle(Palette.bubbleMine),
                                in: Capsule())
                    .foregroundStyle(.white)
                    .disabled(typed.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding(.horizontal, 36)
                Spacer()
                Label("End-to-end encrypted", systemImage: "lock.shield")
                    .font(.footnote).foregroundStyle(Palette.dim).padding(.bottom, 10)
            }
            .padding()
        }
        .onAppear { glow = true }
    }
}

struct Backdrop: View {
    var body: some View {
        ZStack {
            Palette.ink.ignoresSafeArea()
            RadialGradient(colors: [Palette.accent.opacity(0.16), .clear], center: .topLeading, startRadius: 10, endRadius: 520).ignoresSafeArea()
            RadialGradient(colors: [Color(red:0.5,green:0.3,blue:0.8).opacity(0.12), .clear], center: .bottomTrailing, startRadius: 10, endRadius: 560).ignoresSafeArea()
        }
    }
}

// MARK: - Home

struct Home: View {
    @StateObject var mesh: Mesh
    @StateObject private var audio = Audio()
    @State private var tab = 0
    var body: some View {
        ZStack(alignment: .bottom) {
            Backdrop()
            Group {
                switch tab {
                case 0: ChatScreen(mesh: mesh, audio: audio)
                case 1: WalkieScreen(mesh: mesh, audio: audio)
                case 2: PhoneScreen()
                default: NearbyScreen(mesh: mesh)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            TabBar(tab: $tab)
        }
        .onAppear { audio.setup(); mesh.start() }
        .onReceive(mesh.$lastPTT) { if let d = $0?.audio { audio.play(d) } }
    }
}

struct TabBar: View {
    @Binding var tab: Int
    private let items = [("bubble.left.and.bubble.right.fill","Chat"), ("dot.radiowaves.left.and.right","Talk"),
                         ("phone.fill","Call"), ("person.2.fill","Nearby")]
    var body: some View {
        HStack {
            ForEach(items.indices, id: \.self) { i in
                Button { withAnimation(.snappy) { tab = i } } label: {
                    VStack(spacing: 4) {
                        Image(systemName: items[i].0).font(.system(size: 18, weight: .semibold))
                        Text(items[i].1).font(.system(size: 10, weight: .medium))
                    }
                    .foregroundStyle(tab == i ? Palette.accent2 : Palette.dim)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.top, 12).padding(.bottom, 26).padding(.horizontal, 8)
        .background(.ultraThinMaterial)
        .overlay(Rectangle().fill(Palette.hairline).frame(height: 1), alignment: .top)
        .ignoresSafeArea(edges: .bottom)
    }
}

// MARK: - Chat

struct ChatScreen: View {
    @ObservedObject var mesh: Mesh
    @ObservedObject var audio: Audio
    @StateObject private var loc = Location()
    @State private var text = ""
    var body: some View {
        VStack(spacing: 0) {
            HeaderBar(title: "Village Talk", subtitle: mesh.peers.isEmpty ? "No one nearby yet" : "\(mesh.peers.count) nearby", on: !mesh.peers.isEmpty)
            ScrollViewReader { sv in
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(mesh.messages) { m in Bubble(m: m, mine: m.from == mesh.myName, myName: mesh.myName, audio: audio).id(m.id) }
                    }.padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 8)
                }
                .onChange(of: mesh.messages.count) { _ in if let l = mesh.messages.last { withAnimation { sv.scrollTo(l.id, anchor: .bottom) } } }
            }
            Composer(text: $text, audio: audio,
                     onSend: { mesh.send(text: text); text = "" },
                     onVoice: { d in mesh.send(kind: .voice, audio: d) },
                     onLocation: { loc.once { l in if let l { mesh.send(kind: .location, lat: l.coordinate.latitude, lon: l.coordinate.longitude) } } })
        }
        .padding(.bottom, 74)
    }
}

struct Bubble: View {
    let m: Packet; let mine: Bool; let myName: String; let audio: Audio
    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if mine { Spacer(minLength: 48) }
            VStack(alignment: mine ? .trailing : .leading, spacing: 3) {
                if !mine { Text(m.from).font(.system(size: 12, weight: .semibold)).foregroundStyle(Palette.accent2) }
                content
                Text(m.sent, style: .time).font(.system(size: 10)).foregroundStyle(mine ? .white.opacity(0.7) : Palette.dim)
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(mine ? AnyShapeStyle(Palette.bubbleMine) : AnyShapeStyle(Palette.elevated),
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(mine ? .clear : Palette.hairline, lineWidth: 1))
            .foregroundStyle(mine ? .white : Palette.text)
            if !mine { Spacer(minLength: 48) }
        }
    }
    @ViewBuilder var content: some View {
        switch m.kind {
        case .voice:
            Button { if let d = m.audio { audio.play(d) } } label: {
                Label("Voice note", systemImage: "waveform").font(.system(size: 15, weight: .medium))
            }
        case .location:
            if let la = m.lat, let lo = m.lon {
                Link(destination: URL(string: "maps://?q=\(la),\(lo)")!) {
                    Label("Open location", systemImage: "mappin.circle.fill").font(.system(size: 15, weight: .medium))
                }
            }
        default:
            Text(m.display(myName: myName)).font(.system(size: 16)).fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct Composer: View {
    @Binding var text: String
    @ObservedObject var audio: Audio
    var onSend: () -> Void, onVoice: (Data) -> Void, onLocation: () -> Void
    var body: some View {
        HStack(spacing: 10) {
            Button(action: onLocation) { Image(systemName: "location.fill").font(.system(size: 17)).foregroundStyle(Palette.dim) }
            HStack {
                TextField("", text: $text, prompt: Text("Message").foregroundColor(Palette.dim))
                    .foregroundStyle(Palette.text).padding(.vertical, 10).padding(.leading, 14)
                if text.isEmpty {
                    Image(systemName: audio.recording ? "mic.fill" : "mic")
                        .font(.system(size: 18)).foregroundStyle(audio.recording ? .red : Palette.accent2).padding(.trailing, 14)
                        .scaleEffect(audio.recording ? 1.25 : 1)
                        .gesture(DragGesture(minimumDistance: 0)
                            .onChanged { _ in if !audio.recording { audio.start() } }
                            .onEnded { _ in if let d = audio.stop() { onVoice(d) } })
                } else {
                    Button(action: onSend) { Image(systemName: "arrow.up.circle.fill").font(.system(size: 26)).foregroundStyle(Palette.accent) }.padding(.trailing, 6)
                }
            }
            .background(Palette.surface, in: Capsule())
            .overlay(Capsule().stroke(Palette.hairline, lineWidth: 1))
            .animation(.snappy, value: text.isEmpty)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
    }
}

// MARK: - Walkie-talkie

struct WalkieScreen: View {
    @ObservedObject var mesh: Mesh
    @ObservedObject var audio: Audio
    var body: some View {
        VStack(spacing: 0) {
            HeaderBar(title: "Walkie-talkie", subtitle: mesh.peers.isEmpty ? "Waiting for someone nearby" : "Live with \(mesh.peers.count)", on: !mesh.peers.isEmpty)
            Spacer()
            ZStack {
                ForEach(0..<3) { i in
                    Circle().stroke(Palette.accent.opacity(audio.recording ? 0.25 : 0.08), lineWidth: 1)
                        .frame(width: 180 + CGFloat(i) * 60, height: 180 + CGFloat(i) * 60)
                        .scaleEffect(audio.recording ? 1.08 : 1)
                        .animation(.easeOut(duration: 1).repeatForever().delay(Double(i) * 0.2), value: audio.recording)
                }
                Circle().fill(audio.recording ? AnyShapeStyle(LinearGradient(colors: [.red.opacity(0.9), .pink], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(Palette.bubbleMine))
                    .frame(width: 184, height: 184)
                    .shadow(color: (audio.recording ? Color.red : Palette.accent).opacity(0.5), radius: audio.recording ? 34 : 18)
                    .overlay(VStack(spacing: 8) {
                        Image(systemName: "mic.fill").font(.system(size: 52))
                        Text(audio.recording ? "Release to send" : "Hold to talk").font(.display(16))
                    }.foregroundStyle(.white))
                    .scaleEffect(audio.recording ? 1.05 : 1)
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { _ in if !audio.recording { audio.start() } }
                        .onEnded { _ in if let d = audio.stop() { mesh.send(kind: .ptt, audio: d) } })
                    .animation(.snappy, value: audio.recording)
            }
            Spacer()
            if let p = mesh.lastPTT { Label("Last heard from \(p.from)", systemImage: "speaker.wave.2.fill").font(.footnote).foregroundStyle(Palette.dim) }
            Spacer().frame(height: 40)
        }
        .padding(.bottom, 74)
    }
}

// MARK: - Phone call (on your own SIM)

struct PhoneScreen: View {
    @State private var number = ""
    @Environment(\.openURL) private var open
    private let keys = ["1","2","3","4","5","6","7","8","9","+","0","⌫"]
    var body: some View {
        VStack(spacing: 0) {
            HeaderBar(title: "Call a number", subtitle: "On your own phone plan", on: false)
            Spacer()
            Text(number.isEmpty ? " " : number).font(.display(34)).foregroundStyle(Palette.text).frame(height: 44)
            Text("Free if your plan includes the call").font(.footnote).foregroundStyle(Palette.dim).padding(.bottom, 24)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 22), count: 3), spacing: 18) {
                ForEach(keys, id: \.self) { k in
                    Button {
                        if k == "⌫" { if !number.isEmpty { number.removeLast() } } else { number += k }
                    } label: {
                        Text(k).font(.display(28)).foregroundStyle(Palette.text)
                            .frame(width: 72, height: 72)
                            .background(Palette.surface, in: Circle())
                            .overlay(Circle().stroke(Palette.hairline, lineWidth: 1))
                    }
                }
            }.padding(.horizontal, 40)
            Button {
                let clean = number.filter { "+0123456789".contains($0) }
                if let u = URL(string: "tel://\(clean)") { open(u) }
            } label: {
                Image(systemName: "phone.fill").font(.system(size: 26)).foregroundStyle(.white)
                    .frame(width: 72, height: 72).background(Palette.online, in: Circle())
                    .shadow(color: Palette.online.opacity(0.5), radius: 16)
            }
            .padding(.top, 22).opacity(number.filter{$0.isNumber}.count < 3 ? 0.4 : 1)
            .disabled(number.filter{$0.isNumber}.count < 3)
            Spacer().frame(height: 40)
        }
        .padding(.bottom, 74)
    }
}

// MARK: - Nearby

struct NearbyScreen: View {
    @ObservedObject var mesh: Mesh
    var body: some View {
        VStack(spacing: 0) {
            HeaderBar(title: "Nearby", subtitle: "\(mesh.peers.count) connected", on: !mesh.peers.isEmpty)
            ScrollView {
                VStack(spacing: 14) {
                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Connected now").font(.display(16)).foregroundStyle(Palette.text)
                            if mesh.peers.isEmpty {
                                Text("No one yet. Ask a friend to open Village Talk close to you.").font(.subheadline).foregroundStyle(Palette.dim)
                            } else {
                                ForEach(mesh.peers, id: \.self) { p in
                                    HStack { PresenceDot(on: true); Text(p).foregroundStyle(Palette.text); Spacer()
                                        Image(systemName: Crypto.shared.knows(p) ? "lock.fill" : "lock.open").font(.caption).foregroundStyle(Palette.dim) }
                                }
                            }
                        }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            Label("How it reaches far", systemImage: "point.3.connected.trianglepath.dotted").font(.display(15)).foregroundStyle(Palette.accent2)
                            Text("Phones talk directly over Bluetooth and Wi-Fi. Each phone quietly passes messages on, so the more people nearby have Village Talk, the farther a message travels.")
                                .font(.subheadline).foregroundStyle(Palette.dim).lineSpacing(3)
                        }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Card {
                        HStack { Text("You are").foregroundStyle(Palette.dim); Spacer(); Text(mesh.myName).font(.display(15)).foregroundStyle(Palette.text) }.padding(18)
                    }
                }.padding(16)
            }
        }
        .padding(.bottom, 74)
    }
}

// MARK: - Shared header

struct HeaderBar: View {
    let title: String, subtitle: String, on: Bool
    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.display(22)).foregroundStyle(Palette.text)
                HStack(spacing: 6) { PresenceDot(on: on); Text(subtitle).font(.footnote).foregroundStyle(Palette.dim) }
            }
            Spacer()
        }
        .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 12)
    }
}
