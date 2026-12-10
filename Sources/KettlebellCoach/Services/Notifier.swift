import Foundation
import UserNotifications

/// Session reminders as macOS notifications, with "Start now" and "Snooze" buttons. Clicking the notification
/// starts the session too.
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Notifier()

    /// Clicked the notification or "Start now": slot index.
    var onStart: ((Int) -> Void)?
    /// Clicked "Snooze": slot index.
    var onSnooze: ((Int) -> Void)?
    private(set) var allowed = false

    /// Notifications need an app bundle (the installed app); a bare debug build has none.
    private var available: Bool { Bundle.main.bundleIdentifier != nil }
    /// Notifications can be shown. When they can't (debug build, or turned off in System Settings), reminders
    /// open the session window instead.
    var usable: Bool { available && allowed }

    /// Registers the notification buttons and click handling. Asks nothing.
    func configure() {
        guard available else { return }
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        let start = UNNotificationAction(identifier: "start", title: "Start now", options: [.foreground])
        let snooze = UNNotificationAction(identifier: "snooze", title: "Snooze \(Scheduler.snoozeMinutes) min")
        center.setNotificationCategories([UNNotificationCategory(identifier: "session", actions: [start, snooze], intentIdentifiers: [])])
    }

    /// Launch: set up, then ask for permission (a no-op once you've answered). On a new install the first-run setup
    /// asks instead, with `askNow: false` here.
    func setUp(askNow: Bool = true) {
        configure()
        if askNow { requestPermission() } else { refresh() }
    }

    /// Shows the system permission prompt if you haven't answered it yet; `done` gets the current answer.
    func requestPermission(_ done: ((Bool) -> Void)? = nil) {
        guard available else { done?(false); return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
            DispatchQueue.main.async {
                self?.allowed = granted
                done?(granted)
            }
        }
    }

    /// Notifications can be asked for in this build (a bare debug build has no bundle).
    var canAsk: Bool { available }

    /// Your current answer without asking: nil = not asked yet.
    func answer(_ done: @escaping (Bool?) -> Void) {
        guard available else { return done(nil) }
        UNUserNotificationCenter.current().getNotificationSettings { s in
            let answer: Bool? = switch s.authorizationStatus {
            case .authorized, .provisional: true
            case .denied: false
            default: nil
            }
            DispatchQueue.main.async { done(answer) }
        }
    }

    /// Picks up changes made in System Settings › Notifications.
    func refresh() {
        guard available else { return }
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] s in
            let ok = s.authorizationStatus == .authorized || s.authorizationStatus == .provisional
            DispatchQueue.main.async { self?.allowed = ok }
        }
    }

    func notify(_ slot: Slot, day: String) {
        guard usable else { return }
        let content = UNMutableNotificationContent()
        content.title = "Time for a session: \(slot.session.title)"
        content.body = "\(slot.session.kind.label), about \(slot.session.minutes) min. Click to start."
        content.sound = .default
        content.categoryIdentifier = "session"
        content.userInfo = ["slot": slot.index]
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: Self.id(slot.index, day), content: content, trigger: nil))
    }

    /// Removes a reminder from Notification Center once its session is started, done or over.
    func clear(_ index: Int, day: String) {
        guard available else { return }
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [Self.id(index, day)])
    }

    /// A one-off message, such as "updated to 1.4.0". Dropped when notifications are off.
    func post(_ title: String, _ body: String) {
        guard available else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }

    private static func id(_ index: Int, _ day: String) -> String { "session-\(day)-\(index)" }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let slot = response.notification.request.content.userInfo["slot"] as? Int
        let action = response.actionIdentifier
        DispatchQueue.main.async { [weak self] in
            guard let self, let slot else { return }
            switch action {
            case "snooze": onSnooze?(slot)
            case UNNotificationDismissActionIdentifier: break
            default: onStart?(slot)
            }
        }
        completionHandler()
    }
}
