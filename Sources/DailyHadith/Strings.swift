import Foundation

/// Language of the app's own words (menus, buttons, labels). Bangla by default, because the
/// first users are in Bangladesh. The DailyHadith logo and name stay as they are.
/// Separate from the hadith translation language.
enum UILanguage: String, CaseIterable, Identifiable {
    case bn, en
    var id: String { rawValue }
    var displayName: String { self == .bn ? "বাংলা" : "English" }
}

/// Returns the Bangla or the English wording, following Settings › App language.
@MainActor func tr(_ bangla: String, _ english: String) -> String {
    AppModel.shared.uiLanguage == .bn ? bangla : english
}

@MainActor enum Words {
    static var isBangla: Bool { AppModel.shared.uiLanguage == .bn }

    /// Writes digits as Bangla digits in Bangla mode.
    static func digits(_ s: String) -> String {
        guard isBangla else { return s }
        let bn = Array("০১২৩৪৫৬৭৮৯")
        return String(s.map { c in c.wholeNumberValue.map { bn[$0] } ?? c })
    }

    static func number(_ n: Int) -> String { digits(String(n)) }

    static var locale: Locale { Locale(identifier: isBangla ? "bn_BD" : "en_US") }

    static var calendar: Calendar {
        var c = Calendar.current
        c.locale = locale
        return c
    }

    /// "দুপুর ১২:০০" in Bangla, "12:00 PM" in English.
    static func time(_ date: Date) -> String {
        guard isBangla else { return date.formatted(date: .omitted, time: .shortened) }
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        let h = c.hour ?? 0, m = c.minute ?? 0
        let period: String
        switch h {
        case 4..<6: period = "ভোর"
        case 6..<12: period = "সকাল"
        case 12..<15: period = "দুপুর"
        case 15..<18: period = "বিকাল"
        case 18..<20: period = "সন্ধ্যা"
        default: period = "রাত"
        }
        let h12 = h % 12 == 0 ? 12 : h % 12
        return "\(period) " + digits(String(format: "%d:%02d", h12, m))
    }

    /// "আজ, দুপুর ১২:০০" / "Today at 12:00 PM"; older dates with the date.
    static func shortDate(_ date: Date) -> String {
        let cal = Calendar.current
        let t = time(date)
        if cal.isDateInToday(date) { return tr("আজ, \(t)", "Today at \(t)") }
        if cal.isDateInTomorrow(date) { return tr("আগামীকাল, \(t)", "Tomorrow at \(t)") }
        if cal.isDateInYesterday(date) { return tr("গতকাল, \(t)", "Yesterday at \(t)") }
        let d = digits(date.formatted(Date.FormatStyle().day().month(.abbreviated).year().locale(locale)))
        return tr("\(d), \(t)", "\(d) at \(t)")
    }

    /// "সোমবার, ১৪ ডিসেম্বর, ২০২৬" / "Monday, December 14, 2026".
    static func longDate(_ date: Date) -> String {
        digits(date.formatted(Date.FormatStyle().weekday(.wide).day().month(.wide).year().locale(locale)))
    }

    /// "ডিসেম্বর ২০২৬" / "December 2026".
    static func monthYear(_ date: Date) -> String {
        digits(date.formatted(Date.FormatStyle().month(.wide).year().locale(locale)))
    }

    /// "২টি হাদিস" / "2 hadiths".
    static func hadiths(_ n: Int) -> String {
        tr("\(number(n))টি হাদিস", n == 1 ? "1 hadith" : "\(n) hadiths")
    }
}
