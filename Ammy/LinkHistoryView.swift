import SwiftUI

/// What has happened to the link, newest first.
///
/// One timeline rather than two screens. A disconnect that healed and a
/// session that ended are the same question, namely what happened to my connection,
/// and when. The answer reads better interleaved than split in half,
/// because the useful thing is usually whether one lines up with the other.
/// Interruptions are much the more frequent, so the filter exists to stop them
/// hiding the events that actually needed a person.
struct LinkHistoryView: View {
    @EnvironmentObject private var controller: PresenceController
    @State private var failuresOnly = false
    @State private var confirmingClear = false

    private var entries: [LinkEvent] {
        failuresOnly ? controller.events.failures : controller.events.entries
    }

    var body: some View {
        Group {
            if controller.events.entries.isEmpty {
                ContentUnavailableView(
                    "Nothing Yet",
                    systemImage: "checkmark.circle",
                    description: Text("Disconnects and failures will be listed here.")
                )
            } else {
                List {
                    Section {
                        ForEach(entries) { entry in
                            LinkEventRow(entry: entry)
                        }
                    } header: {
                        // The filter is the section's header, not its first row.
                        // As a row with a clear background it had the section's
                        // rounded top. The visible card then began at the second
                        // row, with square corners and a separator line along its
                        // top, under a gap the invisible row took up. The owner
                        // called it weird on 24 Sept 2026. A header is above
                        // the card, so the card rounds its own corners, and the
                        // cell's corner mask, which flattened the picker when it
                        // was a zero-inset row, doesn't reach a header.
                        //
                        // Zero horizontal insets give it the card's full width.
                        // Only the horizontal ones. Zeroing all four (build 109)
                        // also removed the system's gap between a header and its
                        // card, and the picker was on the card's top edge. The
                        // per-edge form, iOS 26, leaves the system's own vertical
                        // spacing in place. The HIG's segmented-control page
                        // gives no placement for iOS.
                        Picker("Show", selection: $failuresOnly) {
                            Text("All").tag(false)
                            Text("Failures").tag(true)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .listRowInsets(.horizontal, 0)
                    }
                }
            }
        }
        .navigationTitle("History")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { LogFile.write("[screen] History opened") }
        .onDisappear { LogFile.write("[screen] History closed") }
        .onChange(of: failuresOnly) { _, only in
            LogFile.write("[screen] History shows \(only ? "Failures" : "All")")
        }
        // The dialog's Cancel is the system's, with no action to log it from.
        // A close with no "Clear History pressed" line before it was a Cancel.
        .onChange(of: confirmingClear) { _, shown in
            if !shown { LogFile.write("[screen] Clear History dialog closed") }
        }
        .toolbar {
            if !controller.events.entries.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Clear", role: .destructive) {
                        confirmingClear = true
                        LogFile.write("[screen] Clear pressed")
                    }
                    // Clearing can't be undone, and the entries worth keeping
                    // are the failures nobody saw, so Clear asks first, as
                    // Phone does before it clears Recents: one destructive
                    // button, and the Cancel the system adds. Its words are
                    // Safari's for clearing its own history. The dialog is
                    // attached to the button, so it opens from the button.
                    .confirmationDialog("Clear History", isPresented: $confirmingClear) {
                        Button("Clear History", role: .destructive) {
                            controller.events.clear()
                            LogFile.write("[screen] Clear History pressed")
                        }
                    }
                }
            }
        }
    }
}

private struct LinkEventRow: View {
    let entry: LinkEvent

    /// The symbol's column grows with Dynamic Type as the symbol does. At a
    /// fixed 18 pt, the symbol spilled onto the text at the larger sizes.
    /// GUESS: 18 at the default size, the fixed width it had before. It isn't
    /// measured against the three symbols.
    @ScaledMetric(relativeTo: .body) private var symbolWidth: CGFloat = 18

    private var tint: Color {
        switch entry.kind {
        case .failed:      return .red
        case .interrupted: return .secondary
        case .recovered:   return .green
        }
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: entry.kind.symbol)
                .foregroundStyle(tint)
                .frame(width: symbolWidth)
                // The row's label says the kind in words instead.
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.summary)
                // Absolute rather than relative. "2 hours ago" reads well for
                // the newest entry and badly for every other one, and the
                // question here is usually whether something lines up with
                // something else that happened.
                Text(entry.at.formatted(date: .abbreviated, time: .shortened))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
        // One VoiceOver stop per entry, starting with its kind. On screen,
        // only the symbol and its colour tell a failure from an interruption
        // with the same summary, such as Timed Out. The Now Playing row uses
        // the same pair of modifiers.
        .accessibilityElement(children: .combine)
        .accessibilityLabel { label in
            Text(entry.kind.label)
            label
        }
    }
}
