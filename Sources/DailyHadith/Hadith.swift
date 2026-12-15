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

// MARK: - Topics

/// What a hadith is about, for choosing which hadiths to receive.
///
/// The source (fawazahmed0/hadith-api) has no tags; its only grouping is Imam al-Bukhari's own
/// 97 books. Each topic is a set of whole books, so a hadith's topic follows from the book
/// al-Bukhari placed it in, never from guessing at its text. Every book belongs to exactly one topic.
enum Topic: String, CaseIterable, Identifiable, Codable {
    case faith, knowledge, purification, prayer, fasting, charity, hajj, hereafter
    case manners, family, dealings, dailyLife, dua, prophets, jihad, law

    var id: String { rawValue }

    @MainActor var title: String {
        switch self {
        case .faith: return tr("ঈমান ও আকীদা", "Faith & Belief")
        case .knowledge: return tr("ইলম ও কুরআন", "Knowledge & Qur'an")
        case .purification: return tr("পবিত্রতা", "Purification")
        case .prayer: return tr("সালাত", "Prayer")
        case .fasting: return tr("সাওম ও রমযান", "Fasting & Ramadan")
        case .charity: return tr("যাকাত ও সাদাকা", "Zakat & Charity")
        case .hajj: return tr("হজ্জ ও উমরাহ", "Hajj & Umrah")
        case .hereafter: return tr("মৃত্যু ও আখিরাত", "Death & the Hereafter")
        case .manners: return tr("আদব ও শিষ্টাচার", "Good Manners")
        case .family: return tr("পরিবার ও বিবাহ", "Family & Marriage")
        case .dealings: return tr("ব্যবসা ও লেনদেন", "Trade & Dealings")
        case .dailyLife: return tr("খাদ্য, পোশাক ও চিকিৎসা", "Food, Dress & Health")
        case .dua: return tr("দুআ ও যিকির", "Du'a & Remembrance")
        case .prophets: return tr("নবী ও সাহাবী", "Prophets & Companions")
        case .jihad: return tr("জিহাদ ও যুদ্ধাভিযান", "Jihad & Expeditions")
        case .law: return tr("বিধান ও বিচার", "Law & Judgments")
        }
    }

    var icon: String {
        switch self {
        case .faith: return "sparkles"
        case .knowledge: return "book.closed"
        case .purification: return "drop"
        case .prayer: return "moon.stars"
        case .fasting: return "moon"
        case .charity: return "hand.raised"
        case .hajj: return "figure.walk"
        case .hereafter: return "hourglass"
        case .manners: return "heart"
        case .family: return "person.2"
        case .dealings: return "scalemass"
        case .dailyLife: return "leaf"
        case .dua: return "hands.sparkles"
        case .prophets: return "person.3"
        case .jihad: return "shield"
        case .law: return "building.columns"
        }
    }

    /// Sahih al-Bukhari book numbers in this topic (names as in the source's metadata).
    var books: Set<Int> {
        switch self {
        case .faith: return [1, 2, 82, 91, 96, 97]            // Revelation, Belief, Divine Will, Dreams, Holding to Qur'an & Sunnah, Tawheed
        case .knowledge: return [3, 65, 66]                  // Knowledge, Tafseer, Virtues of the Qur'an
        case .purification: return Set(4...7)                // Wudu', Ghusl, Menstrual Periods, Tayammum
        case .prayer: return Set(8...22)                     // Salat through Forgetfulness in Prayer
        case .fasting: return Set(30...33)                   // Fasting, Taraweeh, Night of Qadr, I'tikaf
        case .charity: return [24, 51]                       // Zakat, Gifts
        case .hajj: return Set(25...29)                      // Hajj, Umrah, Prevented Pilgrims, Hunting on Pilgrimage, Madinah
        case .hereafter: return [23, 81, 92]                 // Funerals, Softening the Heart, Afflictions & End of the World
        case .manners: return [53, 78, 79]                   // Peacemaking, Good Manners (Adab), Asking Permission
        case .family: return [55, 67, 68, 69, 85]            // Wills, Marriage, Divorce, Supporting the Family, Inheritance
        case .dealings: return Set(34...50).union([52, 54])  // Sales through Makaatib (incl. Oppressions), Witnesses, Conditions
        case .dailyLife: return Set(70...77)                 // Food, Aqiqa, Slaughtering, Adahi, Drinks, Patients, Medicine, Dress
        case .dua: return [80]                               // Invocations
        case .prophets: return Set(59...64)                  // Creation, Prophets, Virtues, Companions, Ansaar, Maghaazi
        case .jihad: return [56, 57, 58]                     // Jihaad, Khumus, Jizyah
        case .law: return [83, 84, 86, 87, 88, 89, 90, 93, 94, 95]   // Oaths, Expiation, Hudood, Diyat, Apostates, Coercion, Tricks, Judgments, Wishes, Truthful Reports
        }
    }

    /// The topic of a Bukhari book. Books not listed above fall under Faith & Belief.
    static func of(book: Int) -> Topic {
        allCases.first { $0.books.contains(book) } ?? .faith
    }
}

extension Hadith {
    var topic: Topic { Topic.of(book: book) }
}
