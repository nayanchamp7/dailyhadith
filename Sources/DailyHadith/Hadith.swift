import Foundation

/// One hadith from Sahih al-Bukhari, with Arabic text and translations.
struct Hadith: Codable, Identifiable, Hashable {
    let n: Int              // Sahih al-Bukhari number (same as sunnah.com)
    let book: Int
    let bookHadith: Int
    let bookName: String
    let ara: String
    let t: [String: String] // translations keyed by language code (ben, eng, ...)

    var id: Int { n }

    var sourceURL: URL { URL(string: "https://sunnah.com/bukhari:\(n)")! }

    func translation(_ lang: HadithLanguage) -> String {
        t[lang.rawValue] ?? t["eng"] ?? ""
    }

    func reference(_ lang: HadithLanguage) -> String {
        "\(lang.collectionName) \(lang.number(n))"
    }
}

private struct HadithFile: Codable {
    let hadiths: [Hadith]
}

enum HadithStore {
    /// All hadiths bundled with the app, keyed by number.
    static let all: [Int: Hadith] = {
        guard let url = Bundle.main.url(forResource: "hadiths", withExtension: "json")
                ?? URL(string: "file://" + FileManager.default.currentDirectoryPath + "/Resources/hadiths.json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(HadithFile.self, from: data) else {
            return [:]
        }
        return Dictionary(uniqueKeysWithValues: file.hadiths.map { ($0.n, $0) })
    }()
}

/// Translation languages available for every bundled hadith.
enum HadithLanguage: String, CaseIterable, Identifiable {
    case ben, eng, urd, ind, tur, fra, rus, tam
    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .ben: return "বাংলা (Bangla)"
        case .eng: return "English"
        case .urd: return "اردو (Urdu)"
        case .ind: return "Bahasa Indonesia"
        case .tur: return "Türkçe (Turkish)"
        case .fra: return "Français (French)"
        case .rus: return "Русский (Russian)"
        case .tam: return "தமிழ் (Tamil)"
        }
    }

    var isRightToLeft: Bool { self == .urd }

    var collectionName: String {
        switch self {
        case .ben: return "সহীহ বুখারী, হাদিস"
        case .urd: return "صحیح بخاری، حدیث"
        case .ind: return "Shahih Bukhari, Hadis"
        case .tur: return "Sahih-i Buhari, Hadis"
        case .fra: return "Sahih al-Bukhari, Hadith"
        case .rus: return "Сахих аль-Бухари, хадис"
        case .tam: return "ஸஹீஹ் புகாரி, ஹதீஸ்"
        case .eng: return "Sahih al-Bukhari, Hadith"
        }
    }

    /// Hadith number written with the language's own digits where common.
    func number(_ n: Int) -> String {
        guard self == .ben else { return String(n) }
        let digits = Array("০১২৩৪৫৬৭৮৯")
        return String(String(n).map { digits[Int(String($0))!] })
    }

    /// The Mac's own language if it is available, otherwise English.
    static var system: HadithLanguage {
        let map: [String: HadithLanguage] = ["bn": .ben, "en": .eng, "ur": .urd, "id": .ind,
                                             "tr": .tur, "fr": .fra, "ru": .rus, "ta": .tam]
        for pref in Locale.preferredLanguages {
            let code = String(pref.prefix(2))
            if let lang = map[code] { return lang }
        }
        return .eng
    }
}
