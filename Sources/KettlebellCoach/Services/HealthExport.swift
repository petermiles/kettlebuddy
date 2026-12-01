import Foundation

/// Hands finished sessions to an iPhone Shortcuts automation that logs them to Apple Health.
///
/// Each finished session becomes one JSON file in iCloud Drive/Kettlebell Buddy/Health/pending.
/// The shortcut logs a workout for every file there, then moves it to ../done. A session with a
/// file in either folder is never written again, so this runs safely on every launch and every log.
enum HealthExport {
    static let folder = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs/Kettlebell Buddy/Health", isDirectory: true)
    private static let queue = DispatchQueue(label: "KettlebellCoach.HealthExport", qos: .utility)

    private struct Workout: Encodable {
        let id: String
        let title: String
        let kind: String
        /// Local time, "yyyy-MM-dd HH:mm:ss", which Shortcuts reads as a date.
        let start: String
        let end: String
        let minutes: Int
        let notes: String
    }

    static func sync(_ records: [SessionRecord]) {
        let done = records.filter { $0.status == .done && $0.minutes > 0 }
        guard !done.isEmpty else { return }
        queue.async { write(done) }
    }

    private static func write(_ records: [SessionRecord]) {
        let fm = FileManager.default
        // No iCloud Drive on this Mac: nothing to sync to.
        guard fm.fileExists(atPath: folder.deletingLastPathComponent().deletingLastPathComponent().path) else { return }
        let pending = folder.appendingPathComponent("pending", isDirectory: true)
        let doneDir = folder.appendingPathComponent("done", isDirectory: true)
        do {
            try fm.createDirectory(at: pending, withIntermediateDirectories: true)
            try fm.createDirectory(at: doneDir, withIntermediateDirectories: true)
        } catch {
            NSLog("KettlebellCoach: can't create Health export folder: \(error)")
            return
        }
        let known = Set(((try? fm.contentsOfDirectory(atPath: pending.path)) ?? [])
            + ((try? fm.contentsOfDirectory(atPath: doneDir.path)) ?? []))
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        for r in records {
            let name = "\(r.day)-\(r.slot).json"
            // iCloud can show a not-yet-downloaded file as ".name.icloud".
            guard !known.contains(name), !known.contains(".\(name).icloud") else { continue }
            let start = r.at.addingTimeInterval(-Double(r.minutes * 60))
            let workout = Workout(
                id: r.id, title: r.title, kind: r.kind.rawValue,
                start: stamp.string(from: start), end: stamp.string(from: r.at), minutes: r.minutes,
                notes: (r.items ?? []).joined(separator: "\n")
            )
            do {
                try encoder.encode(workout).write(to: pending.appendingPathComponent(name), options: .atomic)
            } catch {
                NSLog("KettlebellCoach: can't write Health export \(name): \(error)")
            }
        }
    }

    private static let stamp: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f
    }()
}
