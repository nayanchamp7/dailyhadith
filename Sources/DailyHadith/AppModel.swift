import AppKit
import Foundation
import ServiceManagement
import UserNotifications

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
    case hadiths, settings, notifications
    var id: String { rawValue }
    var title: String {
        switch self {
        case .hadiths: return "Hadiths"
        case .settings: return "Settings"
        case .notifications: return "Enable Notifications"
        }
    }
    var icon: String {
        switch self {
        case .hadiths: return "book"
        case .settings: return "gearshape"
        case .notifications: return "bell.badge"
        }
    }
    var shortcut: Character {
        switch self {
        case .hadiths: return "1"
        case .settings: return "2"
        case .notifications: return "3"
        }
    }
}

@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    static let maxTimesPerDay = 6
    /// macOS keeps at most 64 pending notifications per app; stay below that.
    static let maxPending = 60

    // MARK: Settings (saved in UserDefaults)

    /// Minutes after midnight for each daily slot. Default: 12:00 PM and 5:00 PM.
    @Published var times: [Int] {
        didSet { save(); reschedule() }
    }
    /// "system" or a HadithLanguage raw value.
    @Published var languageChoice: String {
        didSet { save(); reschedule() }
    }
    @Published var launchAtLogin: Bool {
        didSet { save(); applyLaunchAtLogin() }
    }
    /// Reading size for hadith text: 0.9 small, 1 default, 1.15 large, 1.3 extra large.
    @Published var textScale: Double {
        didSet { save() }
    }

    // MARK: State

    @Published private(set) var delivered: [PlanEntry] = []
    @Published private(set) var nextEntry: PlanEntry?
    @Published var authStatus: UNAuthorizationStatus = .notDetermined
    /// Debug snapshots: no calls to the notification system.
    var previewMode = false
    @Published private(set) var loginItemNeedsApproval = false
    @Published var page: Page = .hadiths
    @Published var focusedHadith: Int?

    private var plan = PlanFile()
    private let defaults = UserDefaults.standard
    fileprivate(set) var loading = true

    var language: HadithLanguage {
        HadithLanguage(rawValue: languageChoice) ?? .system
    }

    private init() {
        times = defaults.array(forKey: "times") as? [Int] ?? [12 * 60, 17 * 60]
        languageChoice = defaults.string(forKey: "language") ?? "system"
        launchAtLogin = defaults.object(forKey: "launchAtLogin") as? Bool ?? true
        textScale = defaults.object(forKey: "textScale") as? Double ?? 1.0
        plan = Self.loadPlan()
        delivered = plan.delivered
        loading = false
    }

    private func save() {
        guard !loading else { return }
        defaults.set(times, forKey: "times")
        defaults.set(languageChoice, forKey: "language")
        defaults.set(launchAtLogin, forKey: "launchAtLogin")
        defaults.set(textScale, forKey: "textScale")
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
        let now = Date()
        let center = UNUserNotificationCenter.current()

        // 1. Everything whose time has passed has been delivered.
        let fired = plan.upcoming.filter { $0.date <= now }
        plan.delivered.append(contentsOf: fired)
        plan.used.append(contentsOf: fired.map(\.n))
        plan.upcoming = []

        // 2. Plan the coming days with hadiths not shown yet in this cycle.
        let slots = times.sorted()
        let days = max(1, min(30, Self.maxPending / max(slots.count, 1)))
        let all = Array(HadithStore.all.keys)
        var used = Set(plan.used)
        var cal = Calendar.current
        cal.timeZone = .current
        let today = cal.startOfDay(for: now)
        var requests: [UNNotificationRequest] = []

        for day in 0..<days {
            guard let base = cal.date(byAdding: .day, value: day, to: today) else { continue }
            for minutes in slots {
                guard let date = cal.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: base),
                      date > now.addingTimeInterval(5) else { continue }
                var pool = all.filter { !used.contains($0) }
                if pool.isEmpty {           // every hadith shown: start a new cycle
                    used = []
                    plan.used = []
                    pool = all
                }
                guard let n = pool.randomElement(), let hadith = HadithStore.all[n] else { continue }
                used.insert(n)
                let entry = PlanEntry(date: date, n: n)
                plan.upcoming.append(entry)
                requests.append(makeRequest(entry, hadith, cal))
            }
        }

        center.removeAllPendingNotificationRequests()
        for r in requests {
            center.add(r) { error in
                if let error { AppModel.log("schedule failed: \(error.localizedDescription)") }
            }
        }
        AppModel.log("scheduled \(requests.count) notifications")

        Self.savePlan(plan)
        delivered = plan.delivered
        nextEntry = plan.upcoming.first
    }

    private func makeRequest(_ entry: PlanEntry, _ hadith: Hadith, _ cal: Calendar) -> UNNotificationRequest {
        let lang = language
        let content = UNMutableNotificationContent()
        content.title = "DailyHadith"
        content.subtitle = hadith.reference(lang)
        content.body = hadith.translation(lang)
        content.sound = .default
        content.threadIdentifier = "dailyhadith"
        content.userInfo = ["n": hadith.n]
        let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: entry.date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        return UNNotificationRequest(identifier: "dh-\(entry.id)", content: content, trigger: trigger)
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
