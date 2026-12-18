import AppKit
import SwiftUI
import UserNotifications

@main
struct DailyHadithApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate

    var body: some Scene {
        // The window and menu bar icon are managed by AppDelegate.
        Settings { EmptyView() }
            .commands { AppCommands() }
    }
}

/// App menu: DailyHadith › Settings… (⌘,) opens the Settings page, in the app's language.
struct AppCommands: Commands {
    @ObservedObject var model = AppModel.shared

    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button(tr("সেটিংস…", "Settings…")) {
                model.page = .settings
                (NSApp.delegate as? AppDelegate)?.showWindow()
            }
            .keyboardShortcut(",", modifiers: .command)
        }
        CommandGroup(after: .appInfo) {
            Button(tr("আপডেট দেখুন…", "Check for Updates…")) {
                model.page = .about
                (NSApp.delegate as? AppDelegate)?.showWindow()
                Updater.shared.check()
            }
        }
        CommandGroup(replacing: .newItem) {}
    }
}

/// A Dock app with a star icon in the menu bar too, and one window with the three pages.
/// Closing the window quits the app. Notifications still arrive: they are handed to macOS in advance.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate, NSMenuDelegate {
    private var window: NSWindow?
    private var statusItem: NSStatusItem?
    private var timer: Timer?
    private let model = AppModel.shared

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        if Snapshot.runIfRequested() { NSApp.setActivationPolicy(.accessory); return }
        #endif
        NSApp.setActivationPolicy(.regular)
        UNUserNotificationCenter.current().delegate = self
        setUpMenuBar()
        Updater.shared.start()

        // Diagnostics: `open --env DAILYHADITH_SEND_TEST=1 DailyHadith.app` sends a test notification
        // a few seconds after launch, while the window is in front.
        if ProcessInfo.processInfo.environment["DAILYHADITH_SEND_TEST"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { AppModel.shared.sendTestNotification() }
        }

        model.applyLaunchAtLogin()
        model.registerNotificationActions()
        model.reschedule()
        model.refreshAuthorization()

        // Keep the list and the schedule current while the app runs.
        timer = Timer.scheduledTimer(withTimeInterval: 15 * 60, repeats: true) { _ in
            Task { @MainActor in AppModel.shared.reschedule() }
        }
        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in AppModel.shared.reschedule() }
        }
        NotificationCenter.default.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main) { _ in
            Task { @MainActor in AppModel.shared.reschedule() }
        }

        // First run, or notifications not yet allowed: open the window on the permission page.
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            Task { @MainActor in
                let firstRun = !UserDefaults.standard.bool(forKey: "didFirstRun")
                UserDefaults.standard.set(true, forKey: "didFirstRun")
                if settings.authorizationStatus != .authorized && settings.authorizationStatus != .provisional {
                    self.model.page = .notifications
                    self.showWindow()
                    // Never asked yet: show macOS's own Allow prompt straight away.
                    if settings.authorizationStatus == .notDetermined {
                        self.model.requestAuthorization()
                    }
                } else if firstRun || !Self.launchedAtLogin {
                    self.showWindow()
                }
            }
        }
    }

    /// Clicking the window's close button quits DailyHadith (the owner asked for this on 2026-12-14).
    /// Scheduled notifications are held by macOS and still arrive while the app is not running.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    /// Clicking the Dock icon, or opening the app again (Finder, Spotlight, Launchpad), shows the window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow()
        return true
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        model.refreshAuthorization()
        model.markSeenIfVisible()
    }

    /// When started at login the Mac has only just booted or the user just logged in.
    private static var launchedAtLogin: Bool {
        ProcessInfo.processInfo.systemUptime < 180
    }

    // MARK: Menu bar

    private func setUpMenuBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = Self.menuBarImage()
        item.button?.setAccessibilityLabel("DailyHadith")
        let menu = NSMenu()
        menu.delegate = self      // titles follow the app language; set in menuNeedsUpdate
        menu.addItem(withTitle: "", action: #selector(openHadiths), keyEquivalent: "").target = self
        menu.addItem(withTitle: "", action: #selector(openSettings), keyEquivalent: ",").target = self
        menu.addItem(withTitle: "", action: #selector(openNotifications), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menuNeedsUpdate(menu)
        item.menu = menu
        statusItem = item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let titles = [Page.hadiths.title, Page.settings.title, Page.notifications.title, "",
                      tr("DailyHadith বন্ধ করুন", "Quit DailyHadith")]
        for (item, title) in zip(menu.items, titles) where !item.isSeparatorItem { item.title = title }
    }

    /// The eight-pointed star as a template image, so macOS tints it for light and dark menu bars.
    private static func menuBarImage() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
            let star = EightPointStar().path(in: rect.insetBy(dx: 1, dy: 1)).cgPath
            let inner = EightPointStar().path(in: rect.insetBy(dx: 5, dy: 5)).cgPath
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.addPath(star)
            ctx.addPath(inner)
            ctx.fillPath(using: .evenOdd)
            ctx.fillEllipse(in: CGRect(x: rect.midX - 1.6, y: rect.midY - 1.6, width: 3.2, height: 3.2))
            return true
        }
        image.isTemplate = true
        return image
    }

    @objc private func openHadiths() { model.page = .hadiths; showWindow() }
    @objc private func openSettings() { model.page = .settings; showWindow() }
    @objc private func openNotifications() { model.page = .notifications; showWindow() }

    func showWindow() {
        model.reschedule()
        if window == nil {
            // Opens at the same size as Local (1200 × 780), smaller only if the screen is.
            let visible = NSScreen.main?.visibleFrame.size ?? CGSize(width: 1200, height: 780)
            let size = CGSize(width: min(1200, visible.width - 40), height: min(780, visible.height - 40))
            let w = NSWindow(
                contentRect: NSRect(origin: .zero, size: size),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered, defer: false)
            w.title = "DailyHadith"
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.contentView = NSHostingView(rootView: RootView())
            w.isReleasedWhenClosed = false
            w.center()
            w.setFrameAutosaveName("DailyHadithWindow")
            AppModel.log("window opened at \(Int(w.frame.width)) × \(Int(w.frame.height))")
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        // Activation can finish a moment after the window shows.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.model.markSeenIfVisible() }
    }

    // MARK: Notifications

    /// Show the banner even when the app is in front, and add it to the list.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        AppModel.log("willPresent \(notification.request.identifier) while app is active")
        completionHandler([.banner, .list, .sound])
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            AppModel.shared.reschedule()
            AppModel.shared.markSeenIfVisible()   // arrived while the list is open: already seen
        }
    }

    /// Clicking a notification opens the list at that hadith.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        AppModel.log("didReceive \(response.notification.request.identifier) action=\(response.actionIdentifier)")
        // Book reminder: "বইটি পড়ুন" opens the book in the browser; a click opens the Books page.
        if let slug = response.notification.request.content.userInfo["book"] as? String {
            let openBook = response.actionIdentifier == AppModel.openBookActionID
            Task { @MainActor in
                let model = AppModel.shared
                if openBook, let book = BookStore.book(slug) {
                    model.openBook(book)
                } else {
                    model.page = .books
                    self.showWindow()
                }
                completionHandler()
            }
            return
        }
        let n = response.notification.request.content.userInfo["n"] as? Int
        let isTest = response.notification.request.content.userInfo["test"] as? Bool ?? false
        Task { @MainActor in
            let model = AppModel.shared
            model.reschedule()
            model.page = .hadiths
            model.focusedHadith = isTest ? nil : n
            self.showWindow()
            completionHandler()
        }
    }
}
