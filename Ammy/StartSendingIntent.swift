import AppIntents
import Foundation

/// LAB (start-action-lab, Dec 16, 2026): a Shortcuts action that starts Ammy
/// without bringing it to the screen, so an automation can start it when
/// Music opens.
///
/// Apple documents actions that run in the background (`supportedModes`) and
/// a type for actions that play audio (`AudioPlaybackIntent`), but not
/// whether an app may start audio from such an action. This build finds out
/// on the phone, and every step writes a line. Without the silence, iOS
/// suspends Ammy seconds after the action returns. So the action starts the
/// silence first, and the session only once the silence plays, and a start
/// that iOS refuses sends nothing to the endpoint.
///
/// It sends what the last Start saved, as coming to the front does, and
/// never prompts, because an automation can't answer a prompt. Unlike coming
/// to the front, it ignores a Stop pressed in Ammy, because running the
/// action asks for a start.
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
        LogFile.write("[intent] Start Sending ran, and the app's state was \(DeviceDiagnostics.appState)")

        if controller.isRunning {
            LogFile.write("[intent] already sending, so there was nothing to start")
            return .result()
        }
        // The same two checks as coming to the front: an address is
        // required, a key is optional, and fields edited since the last
        // Start mean the person hasn't finished.
        guard !controller.endpoint.isEmpty else {
            LogFile.write("[intent] not started, because no endpoint is saved")
            throw StartSendingError.noEndpoint
        }
        guard !controller.configChanged else {
            LogFile.write("[intent] not started, because the URL or key changed after the last Start")
            throw StartSendingError.unsavedChange
        }

        guard await controller.startSilenceAlone(tries: 3) else {
            throw StartSendingError.notInBackground
        }
        await controller.start()
        await controller.waitForStartUnderWay()
        guard controller.isRunning else {
            // start() has already written why, and shown it where it can.
            LogFile.write("[intent] the session didn't start")
            controller.stopSilenceAlone()
            throw StartSendingError.notStarted
        }
        LogFile.write("[intent] sending, \(began.millisecondsAgo) ms after the action ran")
        return .result()
    }
}

/// What the Start Sending action says in Shortcuts when it can't start.
enum StartSendingError: Error, CustomLocalizedStringResourceConvertible {
    case noEndpoint
    case unsavedChange
    case notStarted
    case notInBackground

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .noEndpoint:
            return "Ammy doesn’t have an endpoint to send to. Open Ammy, enter a URL, and tap Start."
        case .unsavedChange:
            return "The URL or key in Ammy changed after you last tapped Start. Open Ammy and tap Start."
        case .notStarted:
            return "Ammy couldn’t start. Open Ammy to see why."
        case .notInBackground:
            return "Ammy couldn’t start in the background. Open Ammy to start it."
        }
    }
}
