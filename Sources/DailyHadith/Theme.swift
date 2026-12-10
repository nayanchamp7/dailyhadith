import SwiftUI

/// Green and gold palette.
enum Theme {
    /// Deep emerald green: headers, selected items, buttons.
    static let green = Color(red: 0.07, green: 0.36, blue: 0.24)        // #125C3D
    /// Darker green for gradients.
    static let greenDark = Color(red: 0.03, green: 0.24, blue: 0.16)    // #083D29
    /// Soft gold: accents, borders, ornaments.
    static let gold = Color(red: 0.80, green: 0.64, blue: 0.26)         // #CCA342
    /// Light gold used on green backgrounds.
    static let goldLight = Color(red: 0.93, green: 0.82, blue: 0.53)    // #EDD187

    /// Card background: a faint green tint over the window colour, readable in light and dark mode.
    static let cardFill = Color(nsColor: .textBackgroundColor)
    static let cardTint = green.opacity(0.05)

    static let headerGradient = LinearGradient(
        colors: [greenDark, green], startPoint: .topLeading, endPoint: .bottomTrailing)
}

/// A thin gold rule with a small diamond in the middle.
struct GoldDivider: View {
    var body: some View {
        HStack(spacing: 8) {
            Rectangle().fill(Theme.gold.opacity(0.5)).frame(height: 1)
            Image(systemName: "diamond.fill").font(.system(size: 6)).foregroundStyle(Theme.gold)
            Rectangle().fill(Theme.gold.opacity(0.5)).frame(height: 1)
        }
    }
}

/// Green banner at the top of each page.
struct PageHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 22, weight: .semibold, design: .serif))
                .foregroundStyle(Theme.goldLight)
            Text(subtitle)
                .font(.callout)
                .foregroundStyle(.white.opacity(0.85))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24)
        .padding(.top, 30)
        .padding(.bottom, 18)
        .background(Theme.headerGradient)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.gold).frame(height: 2) }
    }
}

/// Filled green button with gold text.
struct GreenButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Theme.goldLight)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.green.opacity(configuration.isPressed ? 0.8 : 1)))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.gold.opacity(0.6), lineWidth: 1))
    }
}
