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
/// endpoint's; every other code is ignored.
struct CodeScannerSheet: View {
    let onFound: (EndpointCode) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    /// The scanner works on this device. VisionKit needs an A12 or later and
    /// a camera. The row that opens this is hidden where it's false.
    static var isSupported: Bool { DataScannerViewController.isSupported }

    var body: some View {
        NavigationStack {
            Group {
                if DataScannerViewController.isAvailable {
                    CodeScanner { code in
                        onFound(code)
                        dismiss()
                    }
                    .ignoresSafeArea()
                } else {
                    // isAvailable is false when camera access was turned off
                    // for Ammy, or the camera is restricted. Only the first
                    // can be changed on Ammy's page in Settings, so only it
                    // gets the button, as HIG, Writing asks.
                    let restricted = AVCaptureDevice.authorizationStatus(for: .video) == .restricted
                    ContentUnavailableView {
                        Label("Camera Not Available", systemImage: "camera")
                    } description: {
                        Text(restricted
                             ? "Access is restricted on this device, so Ammy can’t use the camera."
                             : "Ammy needs the camera to scan a code.")
                    } actions: {
                        if !restricted {
                            Button("Open Settings") {
                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                    openURL(url)
                                }
                                LogFile.write("[screen] Open Settings pressed on the scanner")
                            }
                        }
                    }
                    .onAppear {
                        LogFile.write("[screen] Scanner shows Camera Not Available, \(restricted ? "restricted" : "with Open Settings", privacy: .public)")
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
        context.coordinator.onFound = onFound
        // Scanning starts once the view is in a window; starting earlier
        // throws. It asks for camera access itself the first time.
        if !scanner.isScanning {
            DispatchQueue.main.async {
                do {
                    try scanner.startScanning()
                } catch {
                    LogFile.write("[scan] couldn't start scanning. \(error)")
                }
            }
        }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(onFound: onFound) }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var onFound: (EndpointCode) -> Void
        private var done = false

        init(onFound: @escaping (EndpointCode) -> Void) { self.onFound = onFound }

        func dataScanner(_ scanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !done else { return }
            for item in addedItems {
                guard case .barcode(let barcode) = item, let text = barcode.payloadStringValue else { continue }
                if let code = EndpointCode.parse(text) {
                    done = true
                    LogFile.write("[scan] scanned an endpoint code with \(code.endpoint == nil ? "no endpoint" : "an endpoint", privacy: .public) and \(code.key.map { "a key of \($0.count) characters" } ?? "no key", privacy: .public)")
                    onFound(code)
                    return
                }
                LogFile.write("[scan] ignored a QR code of \(text.count) characters that isn't an endpoint's")
            }
        }
    }
}
