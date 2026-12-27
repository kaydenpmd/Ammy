import Accessibility
import AVFoundation
import SwiftUI
import VisionKit

/// An endpoint and key handed over by QR code, so neither has to be typed.
///
/// The code is plain JSON, `{"endpoint": "...", "key": "..."}`, the two
/// values under the names a receiver shows them by. Issun draws it on its
/// setup window's Connect your source page (`PairingCode` in Issun), and any
/// other receiver can draw the same. It isn't a link. A link would name an app
/// to open, and the Camera app would offer to open a URL with the key in it.
///
/// Either value may be missing (Issun's owner, 12 Nov 2026). A code with only
/// the key, or only the endpoint, fills in that field and leaves the other as
/// it was.
struct EndpointCode: Decodable, Equatable {
    let endpoint: String?
    let key: String?

    /// Nil for any code that isn't one of these, so scanning a menu's QR
    /// code by mistake changes nothing. It needs at least one of the two, and
    /// an endpoint must be an https URL with a host, the rule
    /// `PresenceRelay.normalised` applies to a typed one.
    static func parse(_ text: String) -> EndpointCode? {
        guard let data = text.data(using: .utf8),
              let code = try? JSONDecoder().decode(EndpointCode.self, from: data)
        else { return nil }
        let key = code.key.flatMap { $0.isEmpty ? nil : $0 }
        var endpoint: String?
        if let typed = code.endpoint?.trimmingCharacters(in: .whitespacesAndNewlines), !typed.isEmpty {
            guard let url = URL(string: typed),
                  url.scheme?.lowercased() == "https",
                  url.host?.isEmpty == false
            else { return nil }
            endpoint = url.absoluteString
        }
        guard endpoint != nil || key != nil else { return nil }
        return EndpointCode(endpoint: endpoint, key: key)
    }
}

/// The scanning sheet: VisionKit's own scanner, the camera with the system's
/// highlighting and guidance, under an inline title with a close button, as a sheet
/// in a system app would have it. Closes itself on the first code that is an
/// endpoint's. Any other code changes nothing, and a line at the foot of the
/// camera says so.
struct CodeScannerSheet: View {
    let onFound: (EndpointCode) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    /// The last code the camera saw isn't an endpoint's.
    @State private var sawOtherCode = false
    /// The camera didn't start, or something took it away.
    @State private var cameraFailed = false

    private static let otherCode = "That QR code can’t be used. Scan the one the receiver shows."

    /// The scanner works on this device. VisionKit needs an A12 or later and
    /// a camera. The row that opens this is hidden where it's false.
    static var isSupported: Bool { DataScannerViewController.isSupported }

    var body: some View {
        NavigationStack {
            Group {
                if DataScannerViewController.isAvailable, !cameraFailed {
                    CodeScanner { code in
                        onFound(code)
                        dismiss()
                    } onOtherCode: {
                        sawOtherCode = true
                        // For each such code, because the line stays up
                        // between them.
                        AccessibilityNotification.Announcement(Self.otherCode).post()
                    } onFailure: {
                        // Nothing has failed while iOS still asks about the
                        // camera.
                        cameraFailed = AVCaptureDevice.authorizationStatus(for: .video) != .notDetermined
                    }
                    .ignoresSafeArea()
                    .safeAreaInset(edge: .bottom) {
                        if sawOtherCode {
                            Text(Self.otherCode)
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(.bar)
                        }
                    }
                } else {
                    // The camera is restricted, or access to it was turned off
                    // for Ammy, or it didn't start. Only access can be changed
                    // on Ammy's page in Settings, so only it gets the button,
                    // as HIG, Writing asks.
                    let access = AVCaptureDevice.authorizationStatus(for: .video)
                    ContentUnavailableView {
                        Label("Camera Not Available", systemImage: "camera")
                    } description: {
                        Text(access == .restricted
                             ? "Access is restricted on this device, so Ammy can’t use the camera."
                             : "Ammy needs the camera to scan a code.")
                    } actions: {
                        if access == .denied {
                            Button("Open Settings") {
                                openURL.appSettings()
                                LogFile.write("[screen] Open Settings pressed on the scanner")
                            }
                        }
                    }
                    .onAppear {
                        LogFile.write("[screen] Scanner shows Camera Not Available, \(access == .restricted ? "restricted" : access == .denied ? "with Open Settings" : "although Ammy has access", privacy: .public)")
                    }
                }
            }
            .navigationTitle("Scan QR Code")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    // Apple's close button with its X, which VoiceOver reads
                    // as "Close". The sheet saves nothing (HIG, Toolbars).
                    Button(role: .close) {
                        dismiss()
                        LogFile.write("[screen] Close pressed on the scanner")
                    }
                }
            }
        }
    }
}

private struct CodeScanner: UIViewControllerRepresentable {
    let onFound: (EndpointCode) -> Void
    let onOtherCode: () -> Void
    let onFailure: () -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isPinchToZoomEnabled: true,
            isGuidanceEnabled: true,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.parent = self
        // Scanning starts once the view is in a window; starting earlier
        // throws. It asks for camera access itself the first time.
        if !scanner.isScanning {
            DispatchQueue.main.async {
                do {
                    try scanner.startScanning()
                } catch {
                    LogFile.write("[scan] couldn't start scanning. \(error)")
                    // Outside a window it was only too early, and the next
                    // update tries again.
                    if scanner.view.window != nil { onFailure() }
                }
            }
        }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var parent: CodeScanner
        private var done = false

        init(parent: CodeScanner) { self.parent = parent }

        func dataScanner(_ scanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !done else { return }
            for item in addedItems {
                guard case .barcode(let barcode) = item, let text = barcode.payloadStringValue else { continue }
                if let code = EndpointCode.parse(text) {
                    done = true
                    LogFile.write("[scan] scanned an endpoint code with \(code.endpoint == nil ? "no endpoint" : "an endpoint", privacy: .public) and \(code.key.map { "a key of \($0.count) characters" } ?? "no key", privacy: .public)")
                    parent.onFound(code)
                    return
                }
                LogFile.write("[scan] a QR code of \(text.count) characters isn't an endpoint's, and the scanner says so")
                parent.onOtherCode()
            }
        }

        /// Someone turned down iOS's question about the camera, or something
        /// else took the camera away.
        func dataScanner(_ scanner: DataScannerViewController, becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable) {
            LogFile.write("[scan] the camera isn't available anymore. \(error)")
            parent.onFailure()
        }
    }
}
