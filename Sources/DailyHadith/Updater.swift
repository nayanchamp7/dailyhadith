import AppKit
import Foundation

/// Updates the app from the project's GitHub Releases, so colleagues never need a new zip.
///
/// The newest release (not drafts or pre-releases) must be tagged with its version ("v1.2.0")
/// and carry the zip made by `scripts/release.sh`. The app checks at launch and every few hours
/// (automatic updates, on by default) or when the user asks ("আপডেট দেখুন"). A newer version is
/// downloaded, checked (same bundle id, the version the tag names, a valid signature) and put in
/// place of the running app. It runs from the next launch; "এখনই রিস্টার্ট করুন" restarts at once.
@MainActor
final class Updater: ObservableObject {
    static let shared = Updater()

    enum State: Equatable {
        case idle
        case checking
        case upToDate
        case downloading(String)
        case installed(String)     // on disk; runs after a restart
        case failed(String)
    }

    @Published private(set) var state: State = .idle
    @Published var automatic: Bool {
        didSet { UserDefaults.standard.set(automatic, forKey: "autoUpdate") }
    }

    /// GitHub's "latest release" for the project. `DAILYHADITH_UPDATE_URL` points it elsewhere (tests).
    private let feedURL = URL(string: ProcessInfo.processInfo.environment["DAILYHADITH_UPDATE_URL"]
                              ?? "https://api.github.com/repos/nayanchamp7/dailyhadith/releases/latest")!
    private var timer: Timer?

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    private init() {
        automatic = UserDefaults.standard.object(forKey: "autoUpdate") as? Bool ?? true
    }

    /// Automatic checks: shortly after launch, then every 6 hours.
    func start() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in self?.automaticCheck() }
        timer = Timer.scheduledTimer(withTimeInterval: 6 * 3600, repeats: true) { _ in
            Task { @MainActor in Updater.shared.automaticCheck() }
        }
    }

    private func automaticCheck() {
        guard automatic else { return }
        switch state {
        case .checking, .downloading, .installed: return
        default: check(manual: false)
        }
    }

    /// Looks for a newer release and installs it. A manual check reports every outcome on the
    /// About page; an automatic one stays quiet unless it installed something.
    func check(manual: Bool = true) {
        switch state {
        case .checking, .downloading: return
        case .installed: if !manual { return }
        default: break
        }
        state = .checking
        AppModel.log("update check (\(manual ? "manual" : "automatic")) at \(feedURL.absoluteString)")
        Task {
            do {
                let release = try await fetchRelease()
                guard Self.isNewer(release.version, than: Self.currentVersion) else {
                    AppModel.log("update: \(Self.currentVersion) is current (latest \(release.version))")
                    state = manual ? .upToDate : .idle
                    return
                }
                if case .installed(let v) = state, v == release.version { return }
                state = .downloading(release.version)
                try await install(release)
                AppModel.log("update: \(release.version) installed, runs after restart")
                state = .installed(release.version)
            } catch {
                AppModel.log("update failed: \(error.localizedDescription)")
                state = manual ? .failed(error.localizedDescription) : .idle
            }
        }
    }

    /// Quits and opens the updated app.
    func restart() {
        let path = Bundle.main.bundlePath
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", "sleep 1; /usr/bin/open \"$0\"", path]
        try? p.run()
        NSApp.terminate(nil)
    }

    // MARK: Steps

    private struct Release { let version: String; let zip: URL }

    private struct GitHubRelease: Decodable {
        struct Asset: Decodable { let name: String; let browser_download_url: URL }
        let tag_name: String
        let assets: [Asset]
    }

    private func fetchRelease() async throws -> Release {
        var request = URLRequest(url: feedURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("DailyHadith-Updater", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode == 404 {
            throw UpdateError(tr("এখনো কোনো আপডেট প্রকাশ হয়নি", "No release has been published yet"))
        }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw UpdateError(tr("আপডেট সার্ভারে পৌঁছানো যায়নি", "Could not reach the update server"))
        }
        let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
        guard let zip = release.assets.first(where: { $0.name.hasSuffix(".zip") }) else {
            throw UpdateError(tr("নতুন ভার্সনের ফাইল পাওয়া যায়নি", "The release has no app file"))
        }
        let version = release.tag_name.trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
        return Release(version: version, zip: zip.browser_download_url)
    }

    private func install(_ release: Release) async throws {
        let current = Bundle.main.bundleURL
        // Opened straight from Downloads or a zip, macOS runs a read-only copy; nothing can be replaced.
        guard !current.path.contains("/AppTranslocation/") else {
            throw UpdateError(tr("অ্যাপটি আগে Applications ফোল্ডারে রাখুন", "Move the app to the Applications folder first"))
        }
        let fm = FileManager.default
        let work = fm.temporaryDirectory.appendingPathComponent("DailyHadith-update-\(UUID().uuidString)")
        try fm.createDirectory(at: work, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: work) }

        let (download, _) = try await URLSession.shared.download(from: release.zip)
        let zip = work.appendingPathComponent("update.zip")
        try fm.moveItem(at: download, to: zip)

        let unpacked = work.appendingPathComponent("unpacked")
        try Self.run("/usr/bin/ditto", ["-x", "-k", zip.path, unpacked.path])
        guard let app = try fm.contentsOfDirectory(at: unpacked, includingPropertiesForKeys: nil)
                .first(where: { $0.pathExtension == "app" }),
              let info = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist")) else {
            throw UpdateError(tr("ডাউনলোড করা ফাইলটি ঠিক নেই", "The downloaded file is not the app"))
        }
        guard info["CFBundleIdentifier"] as? String == Bundle.main.bundleIdentifier,
              info["CFBundleShortVersionString"] as? String == release.version else {
            throw UpdateError(tr("ডাউনলোড করা অ্যাপটি মিলছে না", "The downloaded app does not match"))
        }
        try Self.run("/usr/bin/codesign", ["--verify", "--deep", app.path])
        _ = try fm.replaceItemAt(current, withItemAt: app)
    }

    private static func run(_ tool: String, _ args: [String]) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try p.run()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else {
            throw UpdateError(tr("নতুন ভার্সনটি যাচাই করা যায়নি", "The new version could not be checked"))
        }
    }

    /// "1.10.0" is newer than "1.9.2".
    static func isNewer(_ a: String, than b: String) -> Bool {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }
        let y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) {
            let l = i < x.count ? x[i] : 0, r = i < y.count ? y[i] : 0
            if l != r { return l > r }
        }
        return false
    }
}

struct UpdateError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}
