import SwiftUI

/// A place that Ammy sends what's playing to, as the list under Status shows it.
struct Endpoint: Identifiable, Equatable {
    /// Its address, which no other endpoint has.
    let id: String
    /// What it is, as "Issun on GamingPC".
    let name: String
    /// A word of the Status row: Connected, Connecting or Reconnecting.
    var status: String
}

/// The connection's state, with a spinner while Ammy waits for a push to come
/// back. Once Ammy knows what it's connected to, the row opens into a list of
/// that.
struct StatusRow: View {
    @ObservedObject var controller: PresenceController

    /// Whether the list is open, once someone has opened or closed it.
    @AppStorage("endpoint_list_is_open") private var choice: Bool?

    /// Until then a list this long starts closed. With three endpoints, Key is
    /// still above Stop on an iPhone SE.
    private static let long = 4

    private var isOpen: Binding<Bool> {
        Binding {
            choice ?? (controller.endpoints.count < Self.long)
        } set: { isOpen in
            choice = isOpen
            LogFile.write("[screen] the list under Status \(isOpen ? "opened" : "closed", privacy: .public)")
        }
    }

    var body: some View {
        if controller.endpoints.isEmpty {
            status
        } else {
            DisclosureGroup(isExpanded: isOpen) {
                ForEach(controller.endpoints) { endpoint in
                    LabeledContent(endpoint.name) {
                        // Status says it for the others.
                        if endpoint.status != controller.linkStatus {
                            StateLabel(text: endpoint.status, isWaiting: true)
                        }
                    }
                }
            } label: {
                status
            }
        }
    }

    private var status: some View {
        LabeledContent("Status") {
            StateLabel(text: controller.statusText, isWaiting: controller.resolving)
        }
        .animation(.default, value: controller.resolving)
        // VoiceOver reads the row in one piece.
        .accessibilityElement(children: .combine)
    }
}

/// A connection's state at the end of a row, with a spinner beside it while
/// Ammy waits.
private struct StateLabel: View {
    let text: String
    let isWaiting: Bool

    var body: some View {
        HStack {
            Text(text)
                // At the largest text size "Reconnecting" and its spinner need
                // more room than an iPhone SE has, and iOS broke the word in
                // two. So a word alone gets smaller there.
                .lineLimit(text.contains(" ") ? nil : 1)
                .minimumScaleFactor(0.6)
            if isWaiting {
                ProgressView()
                    // The word says the same.
                    .accessibilityHidden(true)
            }
        }
    }
}
