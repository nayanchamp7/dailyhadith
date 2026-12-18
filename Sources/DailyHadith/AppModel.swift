import AppKit
import Foundation
import ServiceManagement
@preconcurrency import UserNotifications

/// A hadith planned for (or already delivered at) a given time.
struct PlanEntry: Codable, Hashable, Identifiable {
    let date: Date
    let n: Int
    var id: String { "\(Int(date.timeIntervalSince1970))-\(n)" }
}

private struct PlanFile: Codable {
    var delivered: [PlanEntry] = []   // already shown: the in-app list
    var upcoming: [PlanEntry] = []    // scheduled with macOS
    var used: [Int] = []              // shown in the current cycle (no repeats until all are shown)
}

enum Page: String, CaseIterable, Identifiable {
    case hadiths, books, settings, notifications, about
    var id: String { rawValue }
    @MainActor var title: String {
        switch self {
        case .hadiths: return tr("হাদিস", "Hadiths")
        case .books: return tr("বই", "Books")
        case .settings: return tr("সেটিংস", "Settings")
        case .notifications: return tr("নোটিফিকেশন", "Enable Notifications")   // short enough for the sidebar
        case .about: return tr("পরিচিতি", "About")
        }
    }
    var icon: String {
        switch self {
        case .hadiths: return "book"
        case .books: return "books.vertical"
        case .settings: return "gearshape"
        case .notifications: return "bell.badge"
        case .about: return "info.circle"
        }
    }
    /// ⌘1, ⌘2 … in sidebar order.
    var shortcut: Character {
        Character(String((Page.allCases.firstIndex(of: self) ?? 0) + 1))
    }
}

@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    static let maxTimesPerDay = 6
    /// macOS keeps at most 64 pending notifications per app; stay below that.
    /// Planned notifications kept with macOS. Well below its limit of about 64, so that replacing
    /// every slot at once (new times or language) still fits while removed ones are being cleared.
    static let maxPending = 30

    // MARK: Settings (saved in UserDefaults)

    /// Minutes after midnight for each daily slot. Default: 12:00 PM and 5:00 PM.
    @Published var times: [Int] {
        didSet { save(); reschedule() }
    }
    /// "system" or a HadithLanguage raw value.
    @Published var languageChoice: String {
        didSet { save(); reschedule() }
    }
    /// Language of the app's own words. Bangla by default.
    @Published var uiLanguage: UILanguage {
        // The book reminder and its button are worded in the app's language.
        didSet { save(); registerNotificationActions(); scheduleBookReminder() }
    }
    @Published var launchAtLogin: Bool {
        didSet { save(); applyLaunchAtLogin() }
    }
    /// Topics ticked in Settings. All by default. May be empty for a moment ("unselect all",
    /// then pick one): while empty, the schedule keeps the last topics (`activeTopics`).
    @Published var topics: Set<Topic> {
        didSet {
            guard topics != oldValue, !topics.isEmpty, topics != activeTopics else { return }
            activeTopics = topics
            // New topics: pick every upcoming hadith again, so added topics show up right away.
            if !loading { plan.upcoming.removeAll { $0.date > Date() } }
            save(); reschedule()
        }
    }
    /// The topics the schedule uses: the ticked topics, or the last ones while none are ticked.
    private(set) var activeTopics: Set<Topic> = Set(Topic.allCases)
    /// Reading size for hadith text: 0.9 small, 1 default, 1.15 large, 1.3 extra large.
    @Published var textScale: Double {
        didSet { save() }
    }

    // Subject books (hadithbd.com): one daily reminder with the next unread book of a subject.
    /// The chosen subject (BookCategory id). Default: the first, আকিদা.
    @Published var bookCategory: Int {
        didSet { save(); scheduleBookReminder() }
    }
    /// The daily book reminder is off until the user turns it on.
    @Published var bookReminderOn: Bool {
        didSet { save(); scheduleBookReminder() }
    }
    /// Minutes after midnight. Default 9:00 PM.
    @Published var bookReminderTime: Int {
        didSet { save(); scheduleBookReminder() }
    }
    /// Books marked as read (slug → when).
    @Published private(set) var readBooks: [String: Date] {
        didSet { save(); scheduleBookReminder() }
    }
    /// The book the user picked for the reminder, per subject (subject id as text → book slug).
    /// None picked: the first unread book of the subject.
    @Published private(set) var chosenBooks: [String: String] {
        didSet { save(); scheduleBookReminder() }
    }

    // MARK: State

    @Published private(set) var delivered: [PlanEntry] = []
    @Published private(set) var nextEntry: PlanEntry?
    @Published var authStatus: UNAuthorizationStatus = .notDetermined
    /// Debug snapshots: no calls to the notification system.
    var previewMode = false
    @Published private(set) var loginItemNeedsApproval = false
    @Published var page: Page = .hadiths {
        didSet { if page == .hadiths { markSeenIfVisible() } }
    }
    /// Hadiths delivered after this time are unseen: their count is the red badge on the Dock icon.
    /// Saved, so the badge survives quitting (closing the window quits the app).
    private var seenUntil: Date
    /// Delivered hadiths the user has not looked at yet.
    var unseenCount: Int { delivered.filter { $0.date > seenUntil }.count }
    @Published var focusedHadith: Int?
    /// Day shown on the Hadiths page; nil means today (and keeps meaning today after midnight).
    /// Not saved: every launch starts on today.
    @Published var filterDay: Date?

    private var plan = PlanFile()
    /// Increases on every reschedule; an older reschedule that is still waiting does not add its requests.
    private var scheduleGeneration = 0
    private let defaults = UserDefaults.standard
    fileprivate(set) var loading = true

    var language: HadithLanguage {
        HadithLanguage(rawValue: languageChoice) ?? .system
    }

    private init() {
        times = defaults.array(forKey: "times") as? [Int] ?? [12 * 60, 17 * 60]
        languageChoice = defaults.string(forKey: "language") ?? HadithLanguage.ben.rawValue   // Bangla by default
        uiLanguage = UILanguage(rawValue: defaults.string(forKey: "uiLanguage") ?? "") ?? .bn   // Bangla by default
        launchAtLogin = defaults.object(forKey: "launchAtLogin") as? Bool ?? true
        textScale = defaults.object(forKey: "textScale") as? Double ?? 1.0
        bookCategory = defaults.object(forKey: "bookCategory") as? Int ?? 1
        bookReminderOn = defaults.bool(forKey: "bookReminderOn")
        bookReminderTime = defaults.object(forKey: "bookReminderTime") as? Int ?? 21 * 60
        readBooks = (defaults.dictionary(forKey: "readBooks") as? [String: Date]) ?? [:]
        chosenBooks = (defaults.dictionary(forKey: "chosenBooks") as? [String: String]) ?? [:]
        seenUntil = defaults.object(forKey: "seenUntil") as? Date ?? Date()   // first launch: nothing unseen
        let savedTopics = Set((defaults.stringArray(forKey: "topics") ?? []).compactMap(Topic.init(rawValue:)))
        topics = savedTopics.isEmpty ? Set(Topic.allCases) : savedTopics
        activeTopics = topics
        plan = Self.loadPlan()
        delivered = plan.delivered
        loading = false
    }

    private func save() {
        guard !loading else { return }
        defaults.set(times, forKey: "times")
        defaults.set(languageChoice, forKey: "language")
        defaults.set(uiLanguage.rawValue, forKey: "uiLanguage")
        defaults.set(launchAtLogin, forKey: "launchAtLogin")
        defaults.set(textScale, forKey: "textScale")
        defaults.set(activeTopics.map(\.rawValue).sorted(), forKey: "topics")
        defaults.set(bookCategory, forKey: "bookCategory")
        defaults.set(bookReminderOn, forKey: "bookReminderOn")
        defaults.set(bookReminderTime, forKey: "bookReminderTime")
        defaults.set(readBooks, forKey: "readBooks")
        defaults.set(chosenBooks, forKey: "chosenBooks")
        defaults.set(seenUntil, forKey: "seenUntil")
    }

    func setTimesPerDay(_ count: Int) {
        let count = min(max(count, 1), Self.maxTimesPerDay)
        var t = times
        while t.count < count {
            // New slot: 3 hours after the last one, wrapping past midnight.
            t.append(((t.last ?? 9 * 60) + 180) % (24 * 60))
        }
        if t.count > count { t.removeLast(t.count - count) }
        times = t
    }

    // MARK: Scheduling

    /// Moves delivered hadiths into the list, then plans and schedules the next ones.
    func reschedule() {
        guard !loading else { return }
        scheduleBookReminder()
        let now = Date()

        // 1. Everything whose time has passed has been delivered.
        let fired = plan.upcoming.filter { $0.date <= now }
        plan.delivered.append(contentsOf: fired)
        plan.used.append(contentsOf: fired.map(\.n))
        // Only hadiths from the chosen topics.
        let all = HadithStore.all.values.filter { activeTopics.contains($0.topic) }.map(\.n)
        let allowed = Set(all)
        // Slots already planned keep their hadith, so a refresh changes nothing at macOS's end,
        // unless the hadith is no longer in a chosen topic.
        let planned = Dictionary(plan.upcoming.filter { $0.date > now && allowed.contains($0.n) }.map { ($0.date, $0.n) },
                                 uniquingKeysWith: { first, _ in first })
        plan.upcoming = []

        // 2. Plan the coming days with hadiths not shown yet in this cycle.
        let slots = Array(Set(times)).sorted()
        let days = max(1, min(30, Self.maxPending / max(slots.count, 1)))
        var used = Set(plan.used).union(planned.values)
        var cal = Calendar.current
        cal.timeZone = .current
        let today = cal.startOfDay(for: now)
        var requests: [UNNotificationRequest] = []
        // Each planned hadith carries the badge number the Dock icon should show once it arrives,
        // so the badge counts up even while the app is not running.
        let unseenNow = plan.delivered.filter { $0.date > seenUntil }.count

        for day in 0..<days {
            guard let base = cal.date(byAdding: .day, value: day, to: today) else { continue }
            for minutes in slots {
                guard let date = cal.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: base),
                      date > now.addingTimeInterval(5) else { continue }
                var n = planned[date]
                if n == nil {
                    var pool = all.filter { !used.contains($0) }
                    if pool.isEmpty {
                        // Every hadith in the chosen topics has been shown: start a new cycle for
                        // these topics only (other topics keep their history), avoiding the most
                        // recent picks where possible.
                        used.subtract(allowed)
                        plan.used.removeAll { allowed.contains($0) }
                        let recent = Set(plan.upcoming.suffix(max(0, all.count / 2)).map(\.n))
                        pool = all.filter { !recent.contains($0) }
                        if pool.isEmpty { pool = all }
                    }
                    n = pool.randomElement()
                }
                guard let n, let hadith = HadithStore.all[n] else { continue }
                used.insert(n)
                let entry = PlanEntry(date: date, n: n)
                plan.upcoming.append(entry)
                requests.append(makeRequest(entry, hadith, cal, badge: unseenNow + plan.upcoming.count))
            }
        }

        Self.savePlan(plan)
        delivered = plan.delivered
        nextEntry = plan.upcoming.first
        updateBadge()

        scheduleGeneration += 1
        sync(requests, generation: scheduleGeneration, attempt: 1)
    }

    /// Makes macOS's pending notifications match `requests`, changing only what differs.
    ///
    /// macOS drops new requests once an app has about 64 ("Too many requests"), and requests
    /// that were just removed keep counting for a short while. So this never clears everything:
    /// it removes only stale slots, adds only new or changed ones (same identifier replaces),
    /// then checks a few seconds later and adds back anything macOS dropped.
    private func sync(_ requests: [UNNotificationRequest], generation: Int, attempt: Int) {
        let center = UNUserNotificationCenter.current()
        let wanted = Dictionary(requests.map { ($0.identifier, $0) }, uniquingKeysWith: { a, _ in a })
        center.getPendingNotificationRequests { pending in
            Task { @MainActor in
                guard generation == self.scheduleGeneration else { return }   // a newer reschedule took over
                let current = Dictionary(pending.filter { $0.identifier.hasPrefix("dh-") && !$0.identifier.hasPrefix("dh-test") }
                                            .map { ($0.identifier, $0) }, uniquingKeysWith: { a, _ in a })
                let stale = current.keys.filter { wanted[$0] == nil }
                let toAdd = wanted.values.filter { r in
                    guard let existing = current[r.identifier] else { return true }
                    return !Self.sameContent(existing, r)
                }
                if !stale.isEmpty { center.removePendingNotificationRequests(withIdentifiers: Array(stale)) }
                for r in toAdd.sorted(by: { $0.identifier < $1.identifier }) {
                    center.add(r) { error in
                        if let error { AppModel.log("schedule failed: \(error.localizedDescription)") }
                    }
                }
                if attempt == 1 || !toAdd.isEmpty {
                    AppModel.log("sync #\(attempt): want \(wanted.count), had \(current.count), removed \(stale.count), added \(toAdd.count)")
                }
                guard !toAdd.isEmpty || !stale.isEmpty else {
                    if attempt > 1 { AppModel.log("sync #\(attempt): all \(wanted.count) scheduled") }
                    return
                }
                // Check again once macOS has caught up; re-add anything it dropped.
                guard attempt < 4 else {
                    AppModel.log("sync gave up after \(attempt) attempts")
                    return
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(attempt) * 3) {
                    self.sync(requests, generation: generation, attempt: attempt + 1)
                }
            }
        }
    }

    private static func sameContent(_ a: UNNotificationRequest, _ b: UNNotificationRequest) -> Bool {
        a.content.userInfo["n"] as? Int == b.content.userInfo["n"] as? Int
            && a.content.userInfo["lang"] as? String == b.content.userInfo["lang"] as? String
            && a.content.badge == b.content.badge
    }

    private func makeRequest(_ entry: PlanEntry, _ hadith: Hadith, _ cal: Calendar, badge: Int) -> UNNotificationRequest {
        let lang = language
        let content = UNMutableNotificationContent()
        content.title = "DailyHadith"
        content.subtitle = hadith.reference(lang)
        content.body = hadith.translation(lang)
        content.sound = .default
        content.threadIdentifier = "dailyhadith"
        content.badge = NSNumber(value: badge)
        content.userInfo = ["n": hadith.n, "lang": lang.rawValue]
        let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: entry.date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        // One identifier per time slot, so re-adding a slot replaces it instead of adding a new one.
        return UNNotificationRequest(identifier: "dh-\(Int(entry.date.timeIntervalSince1970))",
                                     content: content, trigger: trigger)
    }

    /// Sends one random hadith in a few seconds so the user can check that notifications work.
    /// It is not added to the list.
    func sendTestNotification() {
        guard let hadith = HadithStore.all.values.randomElement() else { return }
        let content = UNMutableNotificationContent()
        content.title = "DailyHadith"
        content.subtitle = hadith.reference(language)
        content.body = hadith.translation(language)
        content.sound = .default
        content.userInfo = ["n": hadith.n, "test": true]
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "dh-test-\(UUID().uuidString)", content: content, trigger: trigger)) { error in
            AppModel.log("test notification: \(error?.localizedDescription ?? "queued")")
        }
    }

    // MARK: Dock badge

    /// Shows the number of unseen hadiths on the Dock icon, like Slack; none, no badge.
    func updateBadge() {
        guard !previewMode else { return }
        let count = unseenCount
        NSApp.dockTile.badgeLabel = count > 0 ? String(count) : nil
        if #available(macOS 14, *) {
            UNUserNotificationCenter.current().setBadgeCount(count)
        }
    }

    /// The user is looking at the hadith list (app in front, window open, Hadiths page):
    /// every delivered hadith counts as seen and the badge goes away.
    func markSeenIfVisible() {
        guard !loading, !previewMode, page == .hadiths, NSApp.isActive,
              NSApp.windows.contains(where: { $0.isVisible && $0.title == "DailyHadith" }) else { return }
        let now = Date()
        // Hadiths that arrived since the last reschedule are still in `upcoming`; they count too.
        let hadUnseen = unseenCount > 0 || plan.upcoming.contains { $0.date <= now }
        seenUntil = now
        save()
        if hadUnseen { AppModel.log("hadiths seen, badge cleared") }
        reschedule()   // new badge numbers for the planned hadiths, and the Dock badge cleared
    }

    // MARK: Subject books

    /// Books of the chosen subject, in reading order.
    var subjectBooks: [Book] { BookStore.books(in: bookCategory) }
    /// The next book to read: the first unread one of the chosen subject.
    /// The book the reminder names: the one the user picked if it is still unread,
    /// else the first unread book of the subject.
    var currentBook: Book? {
        if let slug = chosenBooks[String(bookCategory)], let book = subjectBooks.first(where: { $0.slug == slug }),
           !isRead(book) { return book }
        return subjectBooks.first { !isRead($0) }
    }
    /// Unread books of the subject: the choices for the reminder.
    var unreadSubjectBooks: [Book] { subjectBooks.filter { !isRead($0) } }
    func isRead(_ book: Book) -> Bool { readBooks[book.slug] != nil }

    /// Picks the book the reminder is for.
    func chooseBook(_ book: Book) { chosenBooks[String(book.cat)] = book.slug }

    /// Marks a book read. If it was the reminder's book, the reminder moves to the next unread
    /// book after it in the list (back to the top at the end).
    func markRead(_ book: Book) {
        let wasCurrent = book == currentBook
        if wasCurrent {
            let books = BookStore.books(in: book.cat)
            if let i = books.firstIndex(of: book),
               let next = (books[(i + 1)...] + books[..<i]).first(where: { !isRead($0) }) {
                chosenBooks[String(book.cat)] = next.slug
            }
        }
        readBooks[book.slug] = Date()
    }
    func markUnread(_ book: Book) { readBooks[book.slug] = nil }

    func openBook(_ book: Book) { NSWorkspace.shared.open(book.url) }

    nonisolated static let bookReminderID = "book-reminder"   // not "dh-": the hadith sync leaves it alone
    nonisolated static let bookCategoryID = "book"
    nonisolated static let openBookActionID = "open-book"

    /// One repeating daily notification with the current book. Replaced whenever the book,
    /// subject or time changes; removed when the reminder is off or every book is read.
    func scheduleBookReminder() {
        guard !loading, !previewMode else { return }
        let center = UNUserNotificationCenter.current()
        guard bookReminderOn, let book = currentBook else {
            center.removePendingNotificationRequests(withIdentifiers: [Self.bookReminderID])
            return
        }
        let content = UNMutableNotificationContent()
        content.title = tr("আজকের বই", "Today's book")
        content.subtitle = BookStore.category(bookCategory)?.title ?? ""
        content.body = book.title + "\n" + book.author
        content.sound = .default
        content.threadIdentifier = "dailyhadith-books"
        content.categoryIdentifier = Self.bookCategoryID
        content.userInfo = ["book": book.slug]
        var comps = DateComponents()
        comps.hour = bookReminderTime / 60
        comps.minute = bookReminderTime % 60
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        center.add(UNNotificationRequest(identifier: Self.bookReminderID, content: content, trigger: trigger)) { error in
            AppModel.log("book reminder \(book.slug) at \(comps.hour ?? 0):\(comps.minute ?? 0): \(error?.localizedDescription ?? "scheduled")")
        }
    }

    /// The "বইটি পড়ুন" button on the book reminder.
    func registerNotificationActions() {
        guard !previewMode else { return }
        let open = UNNotificationAction(identifier: Self.openBookActionID, title: tr("বইটি পড়ুন", "Read the book"), options: [])
        let category = UNNotificationCategory(identifier: Self.bookCategoryID, actions: [open], intentIdentifiers: [])
        UNUserNotificationCenter.current().setNotificationCategories([category])
    }

    // MARK: Permission

    func refreshAuthorization() {
        guard !previewMode else { return }
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            Task { @MainActor in
                self.authStatus = settings.authorizationStatus
                AppModel.log("permission=\(settings.authorizationStatus.rawValue) alert=\(settings.alertSetting.rawValue) style=\(settings.alertStyle.rawValue)")
            }
        }
    }

    func requestAuthorization() {
        guard !previewMode else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            AppModel.log("requestAuthorization granted=\(granted) error=\(error.map { String(describing: $0) } ?? "none")")
            Task { @MainActor in
                self.refreshAuthorization()
                self.reschedule()
            }
        }
    }

    func openNotificationSettings() {
        let id = Bundle.main.bundleIdentifier ?? "com.dailyhadith.app"
        let urls = [
            "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(id)",
            "x-apple.systempreferences:com.apple.preference.notifications",
        ]
        for s in urls {
            if let url = URL(string: s), NSWorkspace.shared.open(url) { return }
        }
    }

    // MARK: Launch at login

    func applyLaunchAtLogin() {
        let service = SMAppService.mainApp
        do {
            if launchAtLogin {
                if service.status != .enabled { try service.register() }
            } else if service.status == .enabled || service.status == .requiresApproval {
                try service.unregister()
            }
        } catch {
            NSLog("DailyHadith: launch at login change failed: \(error.localizedDescription)")
        }
        loginItemNeedsApproval = service.status == .requiresApproval
    }

    // MARK: Diagnostics

    /// Appends a line to ~/Library/Application Support/DailyHadith/debug.log (kept under 100 KB).
    nonisolated static func log(_ message: String) {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("DailyHadith", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("debug.log")
        let line = "\(ISO8601DateFormatter().string(from: Date())) \(message)\n"
        if let size = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? Int, size > 100_000 {
            try? FileManager.default.removeItem(at: url)
        }
        if let h = try? FileHandle(forWritingTo: url) {
            h.seekToEndOfFile(); h.write(Data(line.utf8)); try? h.close()
        } else {
            try? Data(line.utf8).write(to: url)
        }
    }

    // MARK: Plan file

    private static var planURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("DailyHadith", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("plan.json")
    }

    private static func loadPlan() -> PlanFile {
        guard let data = try? Data(contentsOf: planURL),
              let plan = try? JSONDecoder().decode(PlanFile.self, from: data) else { return PlanFile() }
        return plan
    }

    private static func savePlan(_ plan: PlanFile) {
        if let data = try? JSONEncoder().encode(plan) {
            try? data.write(to: planURL, options: .atomic)
        }
    }
}

#if DEBUG
extension AppModel {
    /// Debug builds only: fills the list with sample hadiths in memory (nothing saved, nothing scheduled).
    func loadPreviewData(empty: Bool = false) {
        loading = true
        previewMode = true
        let picks = [13, 6018, 6116].filter { HadithStore.all[$0] != nil }
        let fallback = Array(HadithStore.all.keys.sorted().prefix(3))
        let ns = picks.isEmpty ? fallback : picks
        delivered = empty ? [] : ns.enumerated().map { i, n in
            PlanEntry(date: Date().addingTimeInterval(Double(-i) * 18000), n: n)
        }
        nextEntry = PlanEntry(date: Date().addingTimeInterval(3600), n: ns[0])
    }
}
#endif
