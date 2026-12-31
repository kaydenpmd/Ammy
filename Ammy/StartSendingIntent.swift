import AppIntents
import UIKit

/// The Shortcuts action that starts a session without bringing Ammy to the
/// front, so that an automation can start it when Music opens.
///
/// It uses what the last Start saved, as coming to the front does. Where a
/// person would have to do something first, it fails and says what, because
/// nobody is there to answer a question. Unlike coming to the front, it starts
/// again after a Stop, because running the action asks for a start.
///
/// Saved shortcuts find the action by this type's name, so renaming the type
/// would break them.
struct StartSendingIntent: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Start Sending"
    // Typed as the protocol declares it, IntentDescription?, so this is
    // the requirement's value and not a second property beside it.
    static let description: IntentDescription? = IntentDescription("Starts sending what’s playing in Apple Music to your endpoint, without opening Ammy.")
    static let supportedModes: IntentModes = .background

    @MainActor
    func perform() async throws -> some IntentResult {
        let began = Date()
        let controller = PresenceController.shared
        let session = if controller.isRunning {
            "running"
        } else if controller.starting {
            "starting"
        } else if controller.stoppedByUser {
            "ended with Stop"
        } else {
            "none"
        }
        LogFile.write("""
            [intent] Start Sending ran. Ammy = \(DeviceDiagnostics.appState, privacy: .public), \
            device = \(UIApplication.shared.isProtectedDataAvailable ? "unlocked" : "locked", privacy: .public), \
            session = \(session, privacy: .public), \
            silence = \(controller.keepAlive.isPlaying ? "playing" : "not playing", privacy: .public)
            """)
        do {
            try await start(controller)
        } catch {
            LogFile.write("[intent] not sending after \(began.millisecondsAgo) ms, because \(error.rawValue, privacy: .public)")
            throw error
        }
        LogFile.write("[intent] sending, \(began.millisecondsAgo) ms after the action ran")
        return .result()
    }

    @MainActor
    private func start(_ controller: PresenceController) async throws(StartSendingError) {
        controller.stoppedByUser = false
        if controller.isRunning, controller.keepAlive.isPlaying {
            LogFile.write("[intent] already sending, so there's nothing to start")
            return
        }
        // A session whose silence iOS stopped needs only the silence back.
        if !controller.isRunning {
            guard !controller.activeEndpoint.isEmpty else { throw .noEndpoint }
            guard !controller.configChanged else { throw .unsavedChange }
            guard controller.monitor.authorized else { throw .noAccess }
        }
        // Without a session, nothing else would ever stop the silence.
        defer { if !controller.isRunning, !controller.starting { controller.keepAlive.stop() } }
        // The silence comes before the session, because without it iOS
        // suspends Ammy seconds after the action ends. A start that iOS
        // refuses in the background then sends nothing.
        guard await startSilence(controller.keepAlive) else { throw .noSilence }
        if controller.starting {
            LogFile.write("[intent] another start is under way, so the action waits for it")
        }
        await controller.start()
        guard controller.isRunning else { throw .notStarted }
    }

    /// Tries up to three times, a second apart, and returns whether the silence
    /// plays.
    @MainActor
    private func startSilence(_ keepAlive: KeepAlive) async -> Bool {
        for attempt in 1...3 {
            if attempt > 1 { try? await Task.sleep(for: .seconds(1)) }
            keepAlive.start()
            LogFile.write("[intent] the silence \(keepAlive.isPlaying ? "plays" : "doesn't play", privacy: .public) after try \(attempt)")
            if keepAlive.isPlaying { return true }
        }
        return false
    }
}

/// Why the Start Sending action didn't start. The log gets the raw value, and
/// the person gets the words below from Shortcuts. The system shows them as
/// Ammy's, so they name Ammy only where a sentence needs it (HIG, Siri).
enum StartSendingError: String, Error, CustomLocalizedStringResourceConvertible {
    case noEndpoint = "no endpoint is saved"
    case unsavedChange = "the address or key changed after the last Start"
    case noAccess = "Ammy has no access to Media & Apple Music"
    case noSilence = "the silence doesn't play"
    case notStarted = "the session didn't start"

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .noEndpoint:
            "There’s no endpoint to send to. Open Ammy, enter an address, and tap Start."
        case .unsavedChange:
            "The address or key changed after you last tapped Start. Open Ammy and tap Start."
        case .noAccess:
            "Ammy needs access to Media & Apple Music to see what’s playing. Open Ammy to allow it."
        case .noSilence:
            "Sending couldn’t start in the background. Open Ammy to start sending."
        case .notStarted:
            "Sending couldn’t start. Open Ammy to see why."
        }
    }
}
