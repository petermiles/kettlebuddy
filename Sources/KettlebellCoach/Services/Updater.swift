import AppKit
import Foundation

/// Keeps a downloaded copy current. At launch and every few hours it asks GitHub for the latest release; when that
/// is newer, it downloads `KettlebellBuddy-<version>.dmg`, copies the app out of it next to the running one, and swaps
/// it in once no session or check-in window is open, then relaunches. `make install` copies (a LaunchAgent) and
/// `swift build` runs are left alone.
@MainActor
final class Updater {
    static let shared = Updater()

    private static let feed = URL(string: "https://api.github.com/repos/petermiles/kettlebuddy/releases/latest")!
    nonisolated static let releasesPage = URL(string: "https://github.com/petermiles/kettlebuddy/releases/latest")!
    private static let checkEvery: TimeInterval = 6 * 3600
    private static let lastVersionKey = "lastLaunchedVersion"

    /// True while a session or check-in window is open; the swap waits until it closes.
    var busy: () -> Bool = { false }
    /// Shown once after an update installs: the new version.
    var onUpdated: ((String) -> Void)?

    private var staged: (version: String, app: URL)?
    private var lastCheck: Date?
    private var checking = false
    private var timer: Timer?
    /// `--update` debug runs: update even a `make install` copy, and quit after the swap instead of relaunching.
    private var oneShot = false

    var current: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0" }

    /// A downloaded app bundle; `make install` copies have a LaunchAgent and update with `make install`.
    var enabled: Bool {
        let agent = NSHomeDirectory() + "/Library/LaunchAgents/com.petekincaid.kettlebellcoach.plist"
        return Bundle.main.bundleURL.pathExtension == "app" && (oneShot || !FileManager.default.fileExists(atPath: agent))
    }

    func start() {
        let defaults = UserDefaults.standard
        if let last = defaults.string(forKey: Self.lastVersionKey), Self.isNewer(current, than: last) { onUpdated?(current) }
        defaults.set(current, forKey: Self.lastVersionKey)
        guard enabled else { return }
        // A minute after launch, then every 30 min: install a staged update if idle, re-check every few hours.
        DispatchQueue.main.asyncAfter(deadline: .now() + 60) { [weak self] in self?.tick() }
        timer = Timer.scheduledTimer(withTimeInterval: 30 * 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    private func tick() {
        if staged != nil { return installIfIdle() }
        if lastCheck.map({ Date().timeIntervalSince($0) >= Self.checkEvery }) ?? true {
            Task { _ = try? await check() }
        }
    }

    /// Debug: one check and install for this copy. Returns the installed version, nil when already current.
    func updateOnce() async throws -> String? {
        oneShot = true
        guard enabled else { throw UpdateError("Not an app bundle.") }
        return try await check()
    }

    /// "Check for Updates…": says what happened.
    func checkNow() {
        guard enabled else {
            return alert("Updates come from \"make install\"", "This copy was built from source. Pull and run make install to update it.")
        }
        Task {
            do {
                if let version = try await check() {
                    if busy() { alert("Kettlebell Buddy \(version) is ready", "It installs and restarts as soon as this session is over.") }
                } else {
                    alert("You're up to date", "Kettlebell Buddy \(current) is the latest version.")
                }
            } catch {
                alert("Couldn't check for updates", "\(error.localizedDescription)\n\nYou can download the latest version from \(Self.releasesPage.absoluteString).")
            }
        }
    }

    /// Downloads and stages a newer release, then installs it if nothing is open. Returns its version, nil when current.
    @discardableResult
    private func check() async throws -> String? {
        if let staged { installIfIdle(); return staged.version }
        guard !checking else { return nil }
        checking = true
        defer { checking = false }
        lastCheck = Date()

        var request = URLRequest(url: Self.feed)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, _) = try await URLSession.shared.data(for: request)
        let release = try JSONDecoder().decode(Release.self, from: data)
        let version = release.tag_name.hasPrefix("v") ? String(release.tag_name.dropFirst()) : release.tag_name
        guard Self.isNewer(version, than: current) else { return nil }
        guard let asset = release.assets.first(where: { $0.name == "KettlebellBuddy-\(version).dmg" }) else {
            throw UpdateError("Release \(version) has no KettlebellBuddy-\(version).dmg.")
        }

        let (download, _) = try await URLSession.shared.download(from: asset.browser_download_url)
        let installed = Bundle.main.bundleURL
        let bundleID = Bundle.main.bundleIdentifier ?? ""
        let app = try await Task.detached { try Self.stage(dmg: download, version: version, bundleID: bundleID, next: installed) }.value
        staged = (version, app)
        installIfIdle()
        return version
    }

    /// Copies the app out of the disk image to a hidden folder beside the installed app (same volume, so the swap is a rename).
    private nonisolated static func stage(dmg: URL, version: String, bundleID: String, next installed: URL) throws -> URL {
        let fm = FileManager.default
        defer { try? fm.removeItem(at: dmg) }
        let folder = installed.deletingLastPathComponent()
        guard fm.isWritableFile(atPath: folder.path) else {
            throw UpdateError("Can't write to \(folder.path). Download the new version from \(releasesPage.absoluteString).")
        }
        let mount = fm.temporaryDirectory.appendingPathComponent("kettlebell-update-\(UUID().uuidString)")
        try run("/usr/bin/hdiutil", ["attach", dmg.path, "-nobrowse", "-readonly", "-noautoopen", "-mountpoint", mount.path])
        defer { _ = try? run("/usr/bin/hdiutil", ["detach", mount.path, "-force"]) }

        guard let name = try fm.contentsOfDirectory(atPath: mount.path).first(where: { $0.hasSuffix(".app") }),
              let bundle = Bundle(url: mount.appendingPathComponent(name)),
              bundle.bundleIdentifier == bundleID,
              bundle.infoDictionary?["CFBundleShortVersionString"] as? String == version else {
            throw UpdateError("The \(version) disk image doesn't hold a Kettlebell Buddy \(version) app.")
        }
        let staging = folder.appendingPathComponent(".KettlebellBuddy-update", isDirectory: true)
        try? fm.removeItem(at: staging)
        try fm.createDirectory(at: staging, withIntermediateDirectories: true)
        let app = staging.appendingPathComponent(installed.lastPathComponent)
        try run("/usr/bin/ditto", [bundle.bundleURL.path, app.path])
        _ = try? run("/usr/bin/xattr", ["-dr", "com.apple.quarantine", app.path])
        return app
    }

    /// Swaps the staged app in and relaunches, unless a session or check-in window is open.
    private func installIfIdle() {
        guard let staged, !busy() else { return }
        let installed = Bundle.main.bundleURL
        do {
            _ = try FileManager.default.replaceItemAt(installed, withItemAt: staged.app)
        } catch {
            self.staged = nil
            NSLog("Kettlebell Buddy update failed: \(error)")
            return
        }
        try? FileManager.default.removeItem(at: staged.app.deletingLastPathComponent())
        self.staged = nil
        if oneShot { return }
        // The new copy starts once this one has quit (it would otherwise hand over to us and exit).
        let relaunch = Process()
        relaunch.executableURL = URL(fileURLWithPath: "/bin/sh")
        relaunch.arguments = ["-c", "sleep 2; /usr/bin/open \"$0\"", installed.path]
        try? relaunch.run()
        NSApp.terminate(nil)
    }

    private func alert(_ title: String, _ text: String) {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        NSApp.activate(ignoringOtherApps: true)
        a.runModal()
    }

    /// Numeric dotted comparison: 1.10.0 is newer than 1.9.2.
    nonisolated static func isNewer(_ a: String, than b: String) -> Bool {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }, y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) {
            let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
            if p != q { return p > q }
        }
        return false
    }

    @discardableResult
    private nonisolated static func run(_ tool: String, _ args: [String]) throws -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        let out = Pipe()
        p.standardOutput = out
        p.standardError = out
        try p.run()
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        let text = String(decoding: data, as: UTF8.self)
        guard p.terminationStatus == 0 else { throw UpdateError("\(tool) failed: \(text)") }
        return text
    }

    private struct Release: Decodable {
        struct Asset: Decodable {
            let name: String
            let browser_download_url: URL
        }
        let tag_name: String
        let assets: [Asset]
    }
}

struct UpdateError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}
