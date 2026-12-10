#if DEBUG
import AppKit
import SwiftUI

/// Debug builds only: `DAILYHADITH_SNAPSHOT=/dir DailyHadith` writes a PNG of each page and quits.
enum Snapshot {
    @MainActor
    static func runIfRequested() -> Bool {
        guard let dir = ProcessInfo.processInfo.environment["DAILYHADITH_SNAPSHOT"] else { return false }
        let model = AppModel.shared
        model.loadPreviewData()
        if let lang = ProcessInfo.processInfo.environment["DAILYHADITH_LANG"] { model.languageChoice = lang }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 640),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = NSHostingView(rootView: RootView())
        window.orderFrontRegardless()
        var pages = Page.allCases
        func next() {
            guard let page = pages.first else { NSApp.terminate(nil); return }
            pages.removeFirst()
            model.page = page
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                let view = window.contentView!
                if let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                    view.cacheDisplay(in: view.bounds, to: rep)
                    try? rep.representation(using: .png, properties: [:])?
                        .write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(page.rawValue).png"))
                }
                next()
            }
        }
        next()
        return true
    }
}
#endif
