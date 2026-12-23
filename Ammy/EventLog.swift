import Foundation

/// Something that happened to the link, kept so it can be read later.
enum LinkEventKind: String, Codable {
    /// The session ended and will not come back on its own.
    case failed
    /// An established session lost the path and started reconnecting.
    case interrupted
    /// ...and got it back.
    case recovered

    var symbol: String {
        switch self {
        case .failed:      return "exclamationmark.triangle.fill"
        case .interrupted: return "arrow.clockwise"
        case .recovered:   return "checkmark.circle.fill"
        }
    }

    var label: String {
        switch self {
        case .failed:      return "Failed"
        case .interrupted: return "Interrupted"
        case .recovered:   return "Recovered"
        }
    }
}

/// One entry.
///
/// `summary` is the short label of a `FailureNotice`, either `PushOutcome.summary`,
/// or one of the refusals caught before a request is made. Storing the phrase
/// rather than a code keeps an old entry reading as it did when it happened.
/// The popup and the notification show the same notice's `explanation`
/// instead, so the three still describe one event, at two lengths.
struct LinkEvent: Codable, Identifiable {
    let id: UUID
    let at: Date
    let kind: LinkEventKind
    let summary: String

    init(kind: LinkEventKind, summary: String, at: Date = Date()) {
        self.id = UUID()
        self.at = at
        self.kind = kind
        self.summary = summary
    }
}

/// A short, persistent record of what has happened to the link.
///
/// Persistent because of what it is for. The events worth reading are the ones
/// nobody was present for, such as the session that dropped at 3am while the phone
/// was in a pocket, and iOS may well kill the app before anyone opens it
/// again. A log that was only in memory would reliably lose the
/// entries it exists to keep.
@MainActor
final class EventLog: ObservableObject {

    /// More than anyone scrolls, and still small enough that writing the whole
    /// thing on every append costs nothing worth measuring. Interruptions are
    /// far more frequent than failures, so this fills faster than an
    /// errors-only log would, which is the trade for having one timeline.
    private static let limit = 100
    private static let key = "link_events"

    /// Newest first, so the view needs no sorting and the entry that matters
    /// is the one already on screen.
    @Published private(set) var entries: [LinkEvent] = []

    var failures: [LinkEvent] { entries.filter { $0.kind == .failed } }

    init() {
        guard let data = UserDefaults.standard.data(forKey: Self.key),
              let saved = try? JSONDecoder().decode([LinkEvent].self, from: data)
        else { return }
        entries = saved
    }

    func record(_ kind: LinkEventKind, summary: String) {
        entries.insert(LinkEvent(kind: kind, summary: summary), at: 0)
        if entries.count > Self.limit {
            entries.removeLast(entries.count - Self.limit)
        }
        save()
        LogFile.write("[history] \(kind.label, privacy: .public), \(summary, privacy: .public)")
    }

    func clear() {
        let count = entries.count
        entries.removeAll()
        save()
        LogFile.write("[history] cleared \(count) entries")
    }

    /// Written on every change rather than at some tidy exit point, because
    /// there may not be one. See the note above about being killed.
    private func save() {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        UserDefaults.standard.set(data, forKey: Self.key)
    }
}
