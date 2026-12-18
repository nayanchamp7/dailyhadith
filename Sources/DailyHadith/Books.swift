import Foundation

/// A subject on hadithbd.com's book list (https://www.hadithbd.com/books/).
struct BookCategory: Codable, Identifiable, Hashable {
    let id: Int
    let name: String          // Bangla, as on the site

    /// The name in the app's language. Book titles stay Bangla (the books are Bangla).
    @MainActor var title: String {
        tr(name, Self.english[id] ?? name)
    }

    private static let english: [Int: String] = [
        1: "Aqidah (Tawhid)", 2: "Salah (Prayer)", 3: "Zakat", 4: "Sawm (Fasting)", 5: "Hajj",
        6: "Du'a & Dhikr", 7: "Fatwa (Rulings)", 8: "Shirk, Kufr & Bid'ah", 9: "Daily Life & Misc.",
        10: "Biography & History", 11: "Sects & Groups", 12: "Qur'an & Hadith", 13: "Usul (Principles)",
        14: "Magic & Ruqyah", 15: "Da'wah & Tabligh", 16: "Grave, Qiyamah & Hereafter",
        17: "Atheism, Secularism & Other Faiths", 18: "Women", 19: "Sahabah, Tabi'in & After",
        20: "Names & Attributes of Allah", 21: "Haram & Halal",
    ]
}

/// A book on hadithbd.com. Read on the site, in the default browser.
struct Book: Codable, Identifiable, Hashable {
    let cat: Int
    let slug: String
    let title: String
    let author: String
    var id: String { slug }
    var url: URL { URL(string: "https://www.hadithbd.com/books/\(slug)/")! }
}

private struct BookFile: Codable {
    let categories: [BookCategory]
    let books: [Book]
}

/// The bundled book list (Resources/books.json, built by scripts/build_books.py).
enum BookStore {
    private static let file: BookFile = {
        guard let url = Bundle.main.url(forResource: "books", withExtension: "json")
                ?? URL(string: "file://" + FileManager.default.currentDirectoryPath + "/Resources/books.json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(BookFile.self, from: data) else {
            return BookFile(categories: [], books: [])
        }
        return file
    }()

    static var categories: [BookCategory] { file.categories }
    static func category(_ id: Int) -> BookCategory? { file.categories.first { $0.id == id } }
    /// Books of one subject, in the site's order (the reading order).
    static func books(in cat: Int) -> [Book] { file.books.filter { $0.cat == cat } }
    static func book(_ slug: String) -> Book? { file.books.first { $0.slug == slug } }
}
