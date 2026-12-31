import SwiftUI
import CoreText
import UIKit

// MARK: - Palette (Drive For Shine charter, reused by Glozz)

extension Color {
    static let night = Color(hex: 0x070A14)
    static let card = Color(hex: 0x0C1222)
    static let cardHigh = Color(hex: 0x131B30)
    static let neonCyan = Color(hex: 0x2EE6F6)
    static let neonPink = Color(hex: 0xFF4FB0)
    static let ink = Color(hex: 0xF4F6FB)
    static let inkMuted = Color(hex: 0xA9B3C7)
    static let success = Color(hex: 0x3BE38B)
    static let warning = Color(hex: 0xFFB547)
    static let danger = Color(hex: 0xFF5A6E)

    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

extension LinearGradient {
    static let signature = LinearGradient(colors: [.neonCyan, .neonPink], startPoint: .leading, endPoint: .trailing)
    static let signatureDiagonal = LinearGradient(colors: [.neonCyan, .neonPink], startPoint: .topLeading, endPoint: .bottomTrailing)
}

// MARK: - Typography

enum GlozzFont {
    static func register() {
        let names = [
            "BarlowCondensed-ExtraBoldItalic", "BarlowCondensed-BoldItalic",
            "Barlow-Regular", "Barlow-Medium", "Barlow-SemiBold", "Barlow-Bold", "Barlow-ExtraBold",
            "Yellowtail-Regular"
        ]
        for name in names {
            if let url = Bundle.main.url(forResource: name, withExtension: "ttf") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }

    static func configureAppearance() {
        let nav = UINavigationBarAppearance()
        nav.configureWithTransparentBackground()
        nav.backgroundColor = UIColor(Color.night.opacity(0.0))
        let titleColor = UIColor(Color.ink)
        if let large = UIFont(name: "BarlowCondensed-ExtraBoldItalic", size: 38) {
            nav.largeTitleTextAttributes = [.font: large, .foregroundColor: titleColor]
        }
        if let small = UIFont(name: "Barlow-SemiBold", size: 17) {
            nav.titleTextAttributes = [.font: small, .foregroundColor: titleColor]
        }
        let scrolled = UINavigationBarAppearance()
        scrolled.configureWithDefaultBackground()
        scrolled.largeTitleTextAttributes = nav.largeTitleTextAttributes
        scrolled.titleTextAttributes = nav.titleTextAttributes
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().standardAppearance = scrolled
        UINavigationBar.appearance().compactAppearance = scrolled
    }
}

extension Font {
    /// Titles: Barlow Condensed, very bold italic. Use with uppercase text.
    static func display(_ size: CGFloat, relativeTo style: Font.TextStyle = .largeTitle) -> Font {
        .custom("BarlowCondensed-ExtraBoldItalic", size: size, relativeTo: style)
    }
    static func displaySmall(_ size: CGFloat, relativeTo style: Font.TextStyle = .title3) -> Font {
        .custom("BarlowCondensed-BoldItalic", size: size, relativeTo: style)
    }
    static func body(_ size: CGFloat = 16, weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        let name: String
        switch weight {
        case .medium: name = "Barlow-Medium"
        case .semibold: name = "Barlow-SemiBold"
        case .bold: name = "Barlow-Bold"
        case .heavy, .black: name = "Barlow-ExtraBold"
        default: name = "Barlow-Regular"
        }
        return .custom(name, size: size, relativeTo: style)
    }
    /// Handwritten hook: Yellowtail, pink neon, one or two words only.
    static func script(_ size: CGFloat) -> Font {
        .custom("Yellowtail-Regular", size: size, relativeTo: .title)
    }
}

// MARK: - Surfaces

struct NeonBackground: View {
    var body: some View {
        ZStack {
            Color.night
            RadialGradient(colors: [Color.neonCyan.opacity(0.22), .clear], center: .topLeading, startRadius: 0, endRadius: 420)
            RadialGradient(colors: [Color.neonPink.opacity(0.18), .clear], center: .bottomTrailing, startRadius: 0, endRadius: 460)
        }
        .ignoresSafeArea()
    }
}

struct NeonCard: ViewModifier {
    var radius: CGFloat = 18
    var strong: Bool = false
    func body(content: Content) -> some View {
        content
            .background(Color.card, in: .rect(cornerRadius: radius))
            .overlay {
                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(LinearGradient.signatureDiagonal.opacity(strong ? 0.9 : 0.35), lineWidth: 1)
            }
    }
}

extension View {
    func neonCard(radius: CGFloat = 18, strong: Bool = false) -> some View {
        modifier(NeonCard(radius: radius, strong: strong))
    }

    func neonGlow(_ color: Color = .neonCyan) -> some View {
        shadow(color: color.opacity(0.55), radius: 10)
    }

    func glozzScreen() -> some View {
        background(NeonBackground())
            .scrollContentBackground(.hidden)
    }
}

/// Price in a white box, black and very bold — charter rule.
struct PriceTag: View {
    let amount: Double
    var prefix: String? = nil
    var size: CGFloat = 16

    var body: some View {
        HStack(spacing: 3) {
            if let prefix {
                Text(prefix).font(.body(size * 0.72, weight: .semibold))
            }
            Text(amount.euros).font(.body(size, weight: .heavy))
        }
        .foregroundStyle(Color.night)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color.white, in: .rect(cornerRadius: 8))
        .shadow(color: Color.neonCyan.opacity(0.45), radius: 8)
    }
}

struct GlozzWordmark: View {
    var size: CGFloat = 34
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "drop.fill")
                .font(.system(size: size * 0.62, weight: .bold))
                .foregroundStyle(LinearGradient.signatureDiagonal)
            Text("GLOZZ")
                .font(.display(size))
                .foregroundStyle(LinearGradient.signature)
                .neonGlow()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Glozz")
    }
}

struct SectionTitle: View {
    let text: String
    var trailing: String? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text.uppercased())
                .font(.display(24, relativeTo: .title2))
                .foregroundStyle(Color.ink)
            Spacer()
            if let trailing {
                Text(trailing).font(.body(14, weight: .medium)).foregroundStyle(Color.inkMuted)
            }
        }
    }
}

struct GradientButtonStyle: ButtonStyle {
    var enabled: Bool = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body(18, weight: .heavy))
            .foregroundStyle(Color.night)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(LinearGradient.signature, in: .capsule)
            .opacity(enabled ? 1 : 0.4)
            .shadow(color: Color.neonPink.opacity(configuration.isPressed ? 0.2 : 0.45), radius: 14, y: 4)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct ChipView: View {
    let label: String
    let selected: Bool
    var body: some View {
        Text(label)
            .font(.body(15, weight: .semibold))
            .foregroundStyle(selected ? Color.night : Color.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background {
                if selected {
                    Capsule().fill(LinearGradient.signature)
                } else {
                    Capsule().fill(Color.card)
                }
            }
            .overlay {
                if !selected {
                    Capsule().strokeBorder(Color.white.opacity(0.1), lineWidth: 1)
                }
            }
    }
}

struct StatusBadge: View {
    let status: BookingStatus
    var body: some View {
        Text(status.label)
            .font(.body(12, weight: .bold))
            .foregroundStyle(status.color)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(status.color.opacity(0.14), in: .capsule)
    }
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String
    var body: some View {
        ContentUnavailableView {
            Label {
                Text(title).font(.body(20, weight: .bold))
            } icon: {
                Image(systemName: icon).foregroundStyle(LinearGradient.signatureDiagonal)
            }
        } description: {
            Text(message).font(.body(15))
        }
    }
}

// MARK: - Formatting

extension Double {
    var euros: String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "fr_FR")
        f.numberStyle = .currency
        f.currencyCode = "EUR"
        f.maximumFractionDigits = self.rounded() == self ? 0 : 2
        return f.string(from: NSNumber(value: self)) ?? "\(self) €"
    }
}

extension Date {
    var frDay: String { formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "fr_FR"))).capitalized }
    var frShort: String { formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "fr_FR"))) }
    var frTime: String { formatted(.dateTime.hour().minute().locale(Locale(identifier: "fr_FR"))) }
}
