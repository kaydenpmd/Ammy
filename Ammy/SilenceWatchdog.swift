import Foundation
import UserNotifications

/// An inverted dead-man's switch.
///
/// A dead app cannot notify you that it died. A living one can leave a note
/// that goes off if it stops. So this schedules a notification 15 minutes out
/// and pushes the deadline back on every successful relay push. While Ammy is
/// alive the notification never arrives, and if iOS kills the app the pending
/// request stays in the notification daemon and fires on schedule. That is why
/// it survives force quit, eviction and reboot. It no longer depends on this
/// process existing. Don't replace it with something that tries to detect
/// death directly; there is nothing left running to do the detecting.
///
/// The premise is only true if a notification can be scheduled at all, and that
/// requires authorization. Requesting it is not optional, because `add(_:)` on an
/// unauthorized center succeeds silently and delivers nothing, which looks
/// exactly like a working watchdog that never needed to fire.
@MainActor
final class SilenceWatchdog: NSObject, UNUserNotificationCenterDelegate {

    /// Reusing one identifier means each schedule *replaces* the pending
    /// request instead of stacking hundreds of them.
    private static let requestID = "ammy.silence"

    /// Same discipline for the failure note. A second failure replaces the
    /// first rather than adding a second banner.
    private nonisolated static let failureID = "ammy.failure"

    /// Comfortably longer than the 30s heartbeat, so ordinary network jitter
    /// or a brief backgrounding never trips it.
    private static let delay: TimeInterval = 15 * 60

    private let center = UNUserNotificationCenter.current()
    private var authorized = false

    override init() {
        super.init()
        center.delegate = self
        // What iOS says in place of a notice's own words for someone who
        // hides previews: the kind of news, without its details (HIG,
        // Notifications).
        center.setNotificationCategories([
            UNNotificationCategory(identifier: Self.requestID, actions: [], intentIdentifiers: [],
                                   hiddenPreviewsBodyPlaceholder: "Updates stopped"),
            UNNotificationCategory(identifier: Self.failureID, actions: [], intentIdentifiers: [],
                                   hiddenPreviewsBodyPlaceholder: "Connection problem"),
        ])
    }

    /// iOS shows none of an app's notices while the app is in front, unless
    /// it says so here. A failure's notice is sent then only when it can't
    /// be on the screen, such as when a Shortcut asked for a notification
    /// (`ammy://notify`) and hasn't switched away from Ammy yet.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        notification.request.identifier == Self.failureID ? [.banner, .list, .sound] : []
    }

    /// Ask once. Safe to call on every start, because iOS only prompts the first time
    /// and returns the existing answer afterwards. The answer goes in the log
    /// file, so a notice that never came can be told from one that wasn't
    /// allowed.
    func requestAuthorizationIfNeeded() async {
        do {
            authorized = try await center.requestAuthorization(options: [.alert, .sound])
            LogFile.write("[notifications] \(authorized ? "allowed" : "not allowed", privacy: .public)")
        } catch {
            authorized = false
            LogFile.write("[notifications] couldn't ask to send notifications. \(error)")
        }
    }

    /// Push the deadline back. Call after every successful push, including
    /// "nothing playing" ones. This measures whether the app is alive, not
    /// whether music is playing.
    func postpone() {
        guard authorized else { return }

        // Short on purpose, because a notification is scanned, not read. And "Not
        // Running" states the current fact without asserting a history the
        // watchdog cannot know. After a reboot the app never started at all,
        // so "stopped" would be wrong. Resist adding a guess at the cause;
        // force quit, a reboot and a dead battery all look identical from here.
        // iOS shows Ammy's name and icon above it, so the words leave the
        // name out, and the body is a sentence with no task (HIG, Notifications).
        let content = UNMutableNotificationContent()
        content.title = "Not Running"
        content.body = "The endpoint isn’t getting updates."
        content.sound = .default
        content.categoryIdentifier = Self.requestID

        let request = UNNotificationRequest(
            identifier: Self.requestID,
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: Self.delay, repeats: false)
        )

        center.add(request) { error in
            if let error {
                LogFile.write("[notifications] couldn't schedule the notice for a silence. \(error)")
            }
        }
    }

    /// Report that the session ended on its own, right now.
    ///
    /// The inverse of the watchdog above, and it is here because this type
    /// owns the authorization both depend on. The watchdog has to schedule
    /// ahead because nothing will be alive to send a notification; this fires from inside the
    /// failure itself, while the app is still running, so it can deliver
    /// immediately with a nil trigger.
    ///
    /// The same explanation the popup would have shown, so the banner and the
    /// screen can never say two different things about the same failure.
    /// Only the last sentence differs. Opening Ammy is what retries from
    /// here, because coming to the front restarts a session that failed.
    func reportFailure(_ notice: FailureNotice) {
        guard authorized else {
            LogFile.write("[notifications] no notice for \(notice.summary, privacy: .public), because notifications aren't allowed")
            return
        }

        let content = UNMutableNotificationContent()
        content.title = PushOutcome.failureTitle
        content.body = notice.explanation + " Open Ammy to try again."
        content.sound = .default
        content.categoryIdentifier = Self.failureID

        center.add(
            UNNotificationRequest(identifier: Self.failureID, content: content, trigger: nil)
        ) { error in
            if let error {
                LogFile.write("[notifications] couldn't send the notice for \(notice.summary, privacy: .public). \(error)")
            } else {
                LogFile.write("[notifications] sent the notice for \(notice.summary, privacy: .public)")
            }
        }
    }

    /// Stopping on purpose is not a failure, so clear the note.
    ///
    /// Delivered as well as pending, because once a notification has fired it stays in
    /// Notification Center until something removes it, and removePending alone
    /// leaves it there saying Not Running long after Ammy is.
    func cancel() {
        center.removePendingNotificationRequests(withIdentifiers: [Self.requestID])
        center.removeDeliveredNotifications(withIdentifiers: [Self.requestID])
    }

    /// Called whenever the app comes to the front.
    ///
    /// Opening Ammy answers the question either notification was asking,
    /// whether or not it was the notification that brought you here. A banner
    /// still in Notification Center while you are looking at the app
    /// is exactly the stale, contradictory state these are meant to prevent.
    ///
    /// Only *delivered* notices are cleared. The watchdog's pending request is
    /// the live dead-man's switch and must stay armed. Only postpone() and
    /// cancel() have any business touching that.
    func clearDelivered() {
        center.removeDeliveredNotifications(
            withIdentifiers: [Self.requestID, Self.failureID]
        )
    }
}
