import AppKit
import SwiftUI

// MARK: - Colours

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }

    /// A colour that follows the system light / dark appearance.
    static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let hex = isDark ? dark : light
            return NSColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                           green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}

/// Emerald green, kiswa black and metallic gold.
enum Theme {
    // Greens
    static let greenDeep = Color(hex: 0x072E22)
    static let green = Color(hex: 0x0E5239)

    // Kiswa black
    static let kiswa = Color(hex: 0x070707)
    static let kiswaLight = Color(hex: 0x161513)

    // Gold. Bright gold is used only on black or green, where it has strong contrast.
    static let gold = Color(hex: 0xD4AF37)        // classic metallic gold
    static let goldBright = Color(hex: 0xF3D677)  // highlight
    static let goldDeep = Color(hex: 0xA67C1B)    // shadow

    /// Metallic gold: dark, bright, mid, bright, dark, like light on gold thread.
    static let goldGradient = LinearGradient(
        stops: [
            .init(color: Color(hex: 0xA67C1B), location: 0.0),
            .init(color: Color(hex: 0xF3D677), location: 0.3),
            .init(color: Color(hex: 0xD4AF37), location: 0.5),
            .init(color: Color(hex: 0xFBE9A4), location: 0.72),
            .init(color: Color(hex: 0xB8902A), location: 1.0),
        ],
        startPoint: .top, endPoint: .bottom)

    static let goldSheen = LinearGradient(
        colors: [Color(hex: 0xB8902A), Color(hex: 0xF3D677), Color(hex: 0xC9A13A)],
        startPoint: .leading, endPoint: .trailing)

    // Page surfaces (light / dark)
    static let page = Color.adaptive(light: 0xF5EFE0, dark: 0x0D1210)       // parchment
    static let card = Color.adaptive(light: 0xFFFDF6, dark: 0x16201B)
    static let cardBorder = Color.adaptive(light: 0xD9C27A, dark: 0x6B5A26)
    static let text = Color.adaptive(light: 0x1C1A16, dark: 0xF1ECDF)
    static let textSecondary = Color.adaptive(light: 0x5A5446, dark: 0xBDB5A3)
    /// Reference titles: green on light cards, gold on dark cards.
    static let accentText = Color.adaptive(light: 0x0B4A33, dark: 0xE6C65C)
    /// Gold for text on light backgrounds: dark enough to read.
    static let goldText = Color.adaptive(light: 0x7A5A0E, dark: 0xE6C65C)
}

// MARK: - Fonts

enum Fonts {
    /// Page titles and brand: Cochin, an elegant serif.
    static func display(_ size: CGFloat) -> Font { .custom("Cochin", size: size).weight(.bold) }
    /// Headings in the app's language: Cochin for English, Kohinoor Bangla for Bangla
    /// (Cochin has no Bangla letters). The DailyHadith logo always uses `display`.
    @MainActor static func heading(_ size: CGFloat) -> Font {
        Words.isBangla ? .custom("Kohinoor Bangla", size: size * 0.92).weight(.bold) : display(size)
    }
    /// Kiswa band calligraphy: Thuluth, the script used on the kiswa.
    static func thuluth(_ size: CGFloat) -> Font { .custom("Diwan Thuluth", size: size) }
    /// Hadith Arabic: Damascus, a clear Naskh with well-placed vowel marks.
    static func arabic(_ size: CGFloat) -> Font { .custom("Damascus", size: size) }
    /// Decorative Arabic for short phrases.
    static func diwani(_ size: CGFloat) -> Font { .custom("Farah", size: size) }

    /// Reading font for a translation language.
    static func translation(_ lang: HadithLanguage, _ size: CGFloat) -> Font {
        switch lang {
        case .ben: return .custom("Kohinoor Bangla", size: size)
        case .urd: return .custom("Noto Nastaliq Urdu", size: size - 1)
        case .eng, .fra, .ind, .tur: return .custom("Hoefler Text", size: size + 1)
        case .rus, .tam: return .system(size: size)
        }
    }
}

// MARK: - Emblem

/// An eight-pointed star (Rub el Hizb) in metallic gold, with an emerald centre.
struct Emblem: View {
    var size: CGFloat = 28

    var body: some View {
        ZStack {
            star(size).fill(Theme.goldGradient)
            star(size * 0.74).fill(Theme.greenDeep)
            star(size * 0.6).stroke(Theme.goldGradient, lineWidth: max(1, size * 0.035))
            Circle().fill(Theme.goldGradient).frame(width: size * 0.2, height: size * 0.2)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func star(_ s: CGFloat) -> some Shape {
        EightPointStar().size(width: s, height: s).offset(x: (size - s) / 2, y: (size - s) / 2)
    }
}

/// Two squares, one turned 45°, joined into one outline.
struct EightPointStar: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2      // outer point radius
        let inner = r * 0.765                         // where the two squares cross
        var p = Path()
        for i in 0..<16 {
            let angle = Double(i) * .pi / 8 - .pi / 2
            let radius = i.isMultiple(of: 2) ? r : inner
            let pt = CGPoint(x: c.x + CGFloat(cos(angle)) * radius, y: c.y + CGFloat(sin(angle)) * radius)
            i == 0 ? p.move(to: pt) : p.addLine(to: pt)
        }
        p.closeSubpath()
        return p
    }
}

// MARK: - Kiswa header

/// Kiswa black with the faint gold eight-pointed-star pattern. Used by the header and the sidebar.
struct KiswaPattern: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.kiswaLight, Theme.kiswa], startPoint: .top, endPoint: .bottom)
            StarPattern().opacity(0.09)
        }
        .accessibilityHidden(true)
    }
}

/// The gold belt (hizam) of the kiswa: the shahada in gold on plain black, edged by one fine gold line.
struct HizamBand: View {
    var body: some View {
        HStack(spacing: 16) {
            fadeLine(leading: true)
            Emblem(size: 16)
            Text("لَا إِلٰهَ إِلَّا اللّٰهُ مُحَمَّدٌ رَسُولُ اللّٰهِ")
                .font(Fonts.thuluth(38))
                .foregroundStyle(Theme.goldGradient)
                .lineLimit(1)
                .fixedSize()
                .environment(\.layoutDirection, .rightToLeft)
                .offset(y: 4)
            Emblem(size: 16)
            fadeLine(leading: false)
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity)
        .frame(height: 70)
        .background(Theme.kiswa)
        .clipped()
        .overlay(alignment: .top) { Rectangle().fill(Theme.goldSheen).frame(height: 1) }
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.goldSheen).frame(height: 1) }
        .accessibilityHidden(true)
    }

    /// A thin gold line that fades out towards the outer edge.
    private func fadeLine(leading: Bool) -> some View {
        Rectangle()
            .fill(LinearGradient(colors: [Theme.gold.opacity(0), Theme.gold.opacity(0.8)],
                                 startPoint: leading ? .leading : .trailing,
                                 endPoint: leading ? .trailing : .leading))
            .frame(height: 1)
    }
}

/// Page header: kiswa black with the page title in gold, and the gold hizam band below.
struct PageHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                KiswaPattern()
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(Fonts.heading(30))
                        .foregroundStyle(Theme.goldGradient)
                        .accessibilityAddTraits(.isHeader)
                    Text(subtitle)
                        .font(.system(size: 14))
                        .foregroundStyle(Color(hex: 0xE9E2CF))
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 14)
            }
            .frame(height: 104)
            HizamBand()
        }
    }
}

// MARK: - Controls

/// Small gold rule with a star in the middle, used between Arabic and translation.
struct GoldDivider: View {
    var body: some View {
        HStack(spacing: 10) {
            Rectangle().fill(Theme.cardBorder).frame(height: 1)
            EightPointStar().fill(Theme.goldGradient).frame(width: 10, height: 10)
            Rectangle().fill(Theme.cardBorder).frame(height: 1)
        }
        .accessibilityHidden(true)
    }
}

/// Emerald button with gold text and a gold edge.
struct GreenButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Theme.goldBright)
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 9)
                    .fill(LinearGradient(colors: [Theme.green, Theme.greenDeep], startPoint: .top, endPoint: .bottom))
                    .opacity(configuration.isPressed ? 0.85 : 1)
            )
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(Theme.goldGradient, lineWidth: 1))
            .opacity(isEnabled ? 1 : 0.5)
            .contentShape(RoundedRectangle(cornerRadius: 9))
    }
}
