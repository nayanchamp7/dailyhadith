import AppKit
import SwiftUI

/// A hadith as a picture to paste into a chat or post: kiswa band with the DailyHadith name,
/// the Arabic, the translation and the reference on parchment. Always drawn in light colours,
/// whatever the Mac's appearance, so it reads the same for whoever receives it.
struct HadithShareImage: View {
    let hadith: Hadith
    let language: HadithLanguage
    static let width: CGFloat = 760

    var body: some View {
        VStack(spacing: 0) {
            band
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .center, spacing: 10) {
                    Text(hadith.reference(language))
                        .font(Fonts.display(24))
                        .foregroundStyle(Color(hex: 0x0B4A33))
                    Text(tr("সহীহ", "Sahih"))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.goldBright)
                        .padding(.horizontal, 9).padding(.vertical, 3)
                        .background(Capsule().fill(Theme.green))
                        .overlay(Capsule().stroke(Theme.gold.opacity(0.7), lineWidth: 0.75))
                }

                Text(hadith.ara)
                    .font(Fonts.arabic(25))
                    .foregroundStyle(Color(hex: 0x1C1A16))
                    .lineSpacing(10)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .environment(\.layoutDirection, .rightToLeft)
                    .fixedSize(horizontal: false, vertical: true)

                GoldDivider()

                Text(hadith.translation(language))
                    .font(Fonts.translation(language, 19))
                    .foregroundStyle(Color(hex: 0x1C1A16))
                    .lineSpacing(7)
                    .multilineTextAlignment(language.isRightToLeft ? .trailing : .leading)
                    .frame(maxWidth: .infinity, alignment: language.isRightToLeft ? .trailing : .leading)
                    .fixedSize(horizontal: false, vertical: true)

                HStack {
                    if !hadith.bookName.isEmpty {
                        Text(verbatim: tr("অধ্যায় ", "Book ") + Words.number(hadith.book) + ": \(hadith.bookName)")
                            .lineLimit(1)
                    }
                    Spacer(minLength: 12)
                    Text(verbatim: "sunnah.com/bukhari:\(hadith.n)")
                        .foregroundStyle(Color(hex: 0x7A5A0E))
                }
                .font(.system(size: 14))
                .foregroundStyle(Color(hex: 0x5A5446))
            }
            .padding(.horizontal, 36)
            .padding(.top, 30)
            .padding(.bottom, 32)
            .background(Color(hex: 0xFFFDF6))
        }
        .frame(width: Self.width)
        .overlay(Rectangle().stroke(Theme.goldGradient, lineWidth: 3))
        .environment(\.colorScheme, .light)
    }

    private var band: some View {
        HStack(spacing: 12) {
            Emblem(size: 34)
            Text(verbatim: "DailyHadith")
                .font(Fonts.display(24))
                .foregroundStyle(Theme.goldGradient)
            Spacer()
            Text("حديث كل يوم")
                .font(Fonts.diwani(22))
                .foregroundStyle(Color(hex: 0xE9DDB4))
        }
        .padding(.horizontal, 30)
        .padding(.vertical, 16)
        .background(Theme.kiswa)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.goldGradient).frame(height: 2) }
    }

    /// The picture at 2x, ready for the clipboard.
    @MainActor static func render(_ hadith: Hadith, _ language: HadithLanguage) -> NSImage? {
        let renderer = ImageRenderer(content: HadithShareImage(hadith: hadith, language: language))
        renderer.scale = 2
        return renderer.nsImage
    }

    /// Puts the picture on the clipboard as PNG (and TIFF for apps that want it).
    @MainActor @discardableResult
    static func copyToPasteboard(_ hadith: Hadith, _ language: HadithLanguage) -> Bool {
        guard let image = render(hadith, language),
              let tiff = image.tiffRepresentation,
              let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { return false }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setData(png, forType: .png)
        pb.setData(tiff, forType: .tiff)
        return true
    }
}
