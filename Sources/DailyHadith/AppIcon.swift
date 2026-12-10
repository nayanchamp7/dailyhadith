import SwiftUI

/// The app icon artwork: the gold star emblem on kiswa black with a gold band, inside the macOS icon shape.
struct AppIconView: View {
    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width
            let inset = s * 0.1          // macOS icons leave a margin around the shape
            let side = s - inset * 2
            ZStack {
                RoundedRectangle(cornerRadius: side * 0.225, style: .continuous)
                    .fill(LinearGradient(colors: [Theme.green, Theme.greenDeep], startPoint: .top, endPoint: .bottom))
                StarPattern().opacity(0.08)
                    .clipShape(RoundedRectangle(cornerRadius: side * 0.225, style: .continuous))
                RoundedRectangle(cornerRadius: side * 0.225, style: .continuous)
                    .strokeBorder(Theme.goldGradient, lineWidth: side * 0.022)
                RoundedRectangle(cornerRadius: side * 0.19, style: .continuous)
                    .strokeBorder(Theme.gold.opacity(0.5), lineWidth: side * 0.006)
                    .padding(side * 0.045)
                Emblem(size: side * 0.62)
            }
            .frame(width: side, height: side)
            .shadow(color: .black.opacity(0.35), radius: s * 0.02, y: s * 0.012)
            .position(x: s / 2, y: s / 2)
        }
    }
}
