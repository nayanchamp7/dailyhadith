#if DEBUG
import AppKit
import SwiftUI

/// Debug builds only.
///   DAILYHADITH_SNAPSHOT=/dir  writes a PNG of each page and quits.
///     DAILYHADITH_LANG=ben       translation language
///     DAILYHADITH_DARK=1         dark appearance
///     DAILYHADITH_AUTH=0|1|2     notification permission to show (default 2, allowed)
///     DAILYHADITH_EMPTY=1        empty hadith list
///     DAILYHADITH_CALENDAR=1     render only the date filter's calendar (calendar.png)
///     DAILYHADITH_UI=en          app language (bn default)
///     DAILYHADITH_TOPICS=a,b     chosen topics (Topic raw values)
///     DAILYHADITH_HEIGHT=N       window height (default 700)
///     DAILYHADITH_DAYS_AGO=N     date filter on the Hadiths page set to N days ago
///   DAILYHADITH_ICON=/file.png  renders the 1024 px app icon and quits.
enum Snapshot {
    @MainActor
    static func runIfRequested() -> Bool {
        let env = ProcessInfo.processInfo.environment
        if let path = env["DAILYHADITH_ICON"] {
            let renderer = ImageRenderer(content: AppIconView().frame(width: 1024, height: 1024))
            renderer.scale = 1
            renderer.isOpaque = false
            if let cg = renderer.cgImage {
                let rep = NSBitmapImageRep(cgImage: cg)
                try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
            }
            NSApp.terminate(nil)
            return true
        }
        guard let dir = env["DAILYHADITH_SNAPSHOT"] else { return false }
        if env["DAILYHADITH_DARK"] == "1" { NSApp.appearance = NSAppearance(named: .darkAqua) }
        let model = AppModel.shared
        model.loadPreviewData(empty: env["DAILYHADITH_EMPTY"] == "1")
        model.authStatus = UNAuthorizationStatusFrom(env["DAILYHADITH_AUTH"])
        if let lang = env["DAILYHADITH_LANG"] { model.languageChoice = lang }
        if let ui = env["DAILYHADITH_UI"].flatMap(UILanguage.init(rawValue:)) { model.uiLanguage = ui }   // bn or en
        if let c = env["DAILYHADITH_BOOKCAT"].flatMap(Int.init) { model.bookCategory = c }   // Books page subject
        if let r = env["DAILYHADITH_READ"].flatMap(Int.init) {                               // first r books read
            for b in model.subjectBooks.prefix(r) { model.markRead(b) }
        }
        if env["DAILYHADITH_BOOKS_ON"] == "1" { model.bookReminderOn = true }
        if let i = env["DAILYHADITH_CHOOSE"].flatMap(Int.init), model.subjectBooks.indices.contains(i) {
            model.chooseBook(model.subjectBooks[i])                                          // book picked for the reminder
        }
        if let n = env["DAILYHADITH_SHARE"].flatMap(Int.init), let h = HadithStore.all[n] {   // share picture of hadith n
            let lang = HadithLanguage(rawValue: model.languageChoice) ?? .ben
            if let img = HadithShareImage.render(h, lang), let tiff = img.tiffRepresentation,
               let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
                try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("share-\(n).png"))
            }
            if env["DAILYHADITH_SHARE_COPY"] == "1" { HadithShareImage.copyToPasteboard(h, lang) }
        }
        if let t = env["DAILYHADITH_TOPICS"] {   // comma-separated Topic raw values; "|" applies steps in turn
            for step in t.split(separator: "|", omittingEmptySubsequences: false) {
                model.topics = Set(step.split(separator: ",").compactMap { Topic(rawValue: String($0)) })
            }
            let names = { (t: Set<Topic>) in t.map(\.rawValue).sorted().joined(separator: ",") }
            FileHandle.standardError.write("topics ticked=[\(names(model.topics))] schedule=[\(names(model.activeTopics))]\n".data(using: .utf8)!)
        }
        if let ago = env["DAILYHADITH_DAYS_AGO"].flatMap(Int.init) {   // date filter set to N days ago
            model.filterDay = Calendar.current.date(byAdding: .day, value: -ago, to: Date())
        }
        let suffix = env["DAILYHADITH_SUFFIX"] ?? ""
        if env["DAILYHADITH_CALENDAR"] == "1" {
            if env["DAILYHADITH_DARK"] == "1" { NSApp.appearance = NSAppearance(named: .darkAqua) }   // only the date filter's calendar popover
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 300),
                             styleMask: [.borderless], backing: .buffered, defer: false)
            var day = Date()
            w.contentView = NSHostingView(rootView: CalendarPopover(day: Binding(get: { day }, set: { day = $0 }),
                                                          marked: Set(model.delivered.map { Calendar.current.startOfDay(for: $0.date) })) {})
            w.setContentSize(w.contentView!.fittingSize)
            w.orderFrontRegardless()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                let view = w.contentView!
                if let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                    view.cacheDisplay(in: view.bounds, to: rep)
                    try? rep.representation(using: .png, properties: [:])?
                        .write(to: URL(fileURLWithPath: dir).appendingPathComponent("calendar\(suffix).png"))
                }
                NSApp.terminate(nil)
            }
            return true
        }
        let height = env["DAILYHADITH_HEIGHT"].flatMap(Double.init) ?? 700
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1000, height: height),
                              styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
        window.titlebarAppearsTransparent = true
        window.contentView = NSHostingView(rootView: RootView())
        window.orderFrontRegardless()
        var pages = Page.allCases
        func next() {
            guard let page = pages.first else { NSApp.terminate(nil); return }
            pages.removeFirst()
            model.page = page
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                let view = window.contentView!
                if let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                    view.cacheDisplay(in: view.bounds, to: rep)
                    try? rep.representation(using: .png, properties: [:])?
                        .write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(page.rawValue)\(suffix).png"))
                }
                next()
            }
        }
        next()
        return true
    }
}

import UserNotifications
private func UNAuthorizationStatusFrom(_ s: String?) -> UNAuthorizationStatus {
    UNAuthorizationStatus(rawValue: Int(s ?? "2") ?? 2) ?? .authorized
}
#endif
