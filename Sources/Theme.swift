import SwiftUI

/// Village Talk design system — a quiet, premium, late-night palette.
/// Deep ink background, soft porcelain text, one restrained accent. No loud colours.
enum Palette {
    static let ink      = Color(red: 0.043, green: 0.055, blue: 0.075)   // page
    static let surface  = Color(red: 0.078, green: 0.094, blue: 0.125)   // cards
    static let elevated = Color(red: 0.110, green: 0.133, blue: 0.176)   // raised
    static let hairline = Color.white.opacity(0.07)
    static let text     = Color(red: 0.925, green: 0.945, blue: 0.976)
    static let dim      = Color(red: 0.556, green: 0.600, blue: 0.670)
    static let accent   = Color(red: 0.42, green: 0.58, blue: 0.98)      // soft azure
    static let accent2  = Color(red: 0.66, green: 0.73, blue: 1.0)
    static let online   = Color(red: 0.36, green: 0.82, blue: 0.56)
    static let bubbleMine = LinearGradient(colors: [Color(red:0.26,green:0.40,blue:0.86), Color(red:0.36,green:0.50,blue:0.96)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing)
}

extension Font {
    static func display(_ s: CGFloat) -> Font { .system(size: s, weight: .semibold, design: .rounded) }
}

/// A soft raised card.
struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Palette.hairline, lineWidth: 1))
    }
}

/// A small live presence dot that breathes when connected.
struct PresenceDot: View {
    let on: Bool
    @State private var pulse = false
    var body: some View {
        Circle().fill(on ? Palette.online : Palette.dim)
            .frame(width: 9, height: 9)
            .overlay(Circle().stroke(on ? Palette.online.opacity(0.35) : .clear, lineWidth: 6).scaleEffect(pulse ? 1.8 : 1).opacity(pulse ? 0 : 0.8))
            .animation(on ? .easeOut(duration: 1.6).repeatForever(autoreverses: false) : .default, value: pulse)
            .onAppear { pulse = on }
            .onChange(of: on) { pulse = $0 }
    }
}
