import ImageIO
import SwiftUI
import UIKit

extension Bundle {
    /// The version people see, such as "2026.12.17-dev": the date of the
    /// commit CI built, with the dev label every one of the owner's apps
    /// carries (build-ipa.yml). A day's later releases have their number after
    /// the date, such as "2026.12.17.1-dev". There's no build number, the
    /// owner's choice of Dec 17, 2026.
    var displayVersion: String {
        infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
    }

    /// The short SHA of the commit CI built, such as "8291f46", or "local"
    /// for a build made outside CI. It tells two builds of one day apart,
    /// because Ammy has no build number, the owner's choice of Dec 17, 2026.
    /// The log and the push carry it beside the version, and the IPA is named
    /// with it.
    var commit: String {
        infoDictionary?["GitCommit"] as? String ?? "local"
    }

    /// The app's name as the Home Screen shows it: "Ammy". Sent with every push
    /// beside `displayVersion`, so a receiver can say who is sending.
    var displayName: String {
        infoDictionary?["CFBundleDisplayName"] as? String
            ?? infoDictionary?["CFBundleName"] as? String
            ?? "Ammy"
    }
}

@main
struct AmmyApp: App {
    @StateObject private var controller = PresenceController.shared

    init() {
        // The log file's first line, which says what is running, goes in
        // ahead of this one.
        LogFile.write("[app] started")
        SigningExpiry.log()
        DeviceDiagnostics.start()
        // The system's own gray X in the Address and Key fields while they are
        // edited. SwiftUI has no way to ask for it (iOS 27.1), and its fields
        // are UIKit's.
        UITextField.appearance().clearButtonMode = .whileEditing
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(controller)
                .appAnalyticsPage()
        }
    }
}

/// One line of text that scrolls sideways when it doesn't fit, the way
/// Music's player shows a long title, rather than wrapping or cutting it off,
/// with Music's own timing (see the numbers below).
///
/// It rests at the start, scrolls left until a second copy has taken the
/// first one's place, and rests again, so the loop has no seam. The trailing
/// edge fades while the text overflows, and the leading edge fades only the
/// copy that's leaving, so the line's start is never faded, at rest or while
/// its repeat eases into place, as in Music. Text that fits never moves, and
/// with Reduce Motion on nothing moves. It truncates, as Apple's players do.
///
/// Position comes from the clock rather than from an animation, so a new
/// `since` starts the line from rest, and nothing keeps running after it.
private struct MarqueeLine: View {
    let text: Text
    /// When the loops began. The Now Playing row passes the moment its song
    /// changed, the same moment to the title and the artist.
    let since: Date
    /// How far the longest line scrolling beside this one travels in a loop,
    /// as `Travel` reports it. Music's title and artist share one loop, as
    /// long as the longer line needs. They set off together, the longer one
    /// eases into its stop, and the shorter one, moving at the same pace,
    /// stops where it runs out. 0 for a line on its own.
    var loopTravel: CGFloat = 0
    /// What VoiceOver reads, where the text alone doesn't say it. A symbol in
    /// `text` loses its own label when the text becomes this line's label:
    /// VoiceOver read an explicit title as "Don't Chart" and left out
    /// "Explicit" (the listing pictures' accessibility trees, Dec 16, 2026).
    var label: Text?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var textWidth: CGFloat = 0
    @State private var boxWidth: CGFloat = 0

    // Music's own timing, from Apple's code and from the owner's screen
    // recording (CLAUDE.md, Open work item 10). Music's MarqueeView, in a
    // decompiled iOS 26.1, waits 3 s, scrolls at 30 pt/s, and sets
    // ease-in-ease-out as the timing function of each whole loop. The
    // recording of iOS 27.2 on an SE agrees. Fitted freely, two titles held
    // 3.01 and 3.02 s and scrolled at 30.0 pt/s, and each loop began 0 to
    // 25 ms after 3 s plus the distance at 30 pt/s, the moment Music takes to
    // start the next. Played through every frame, this puts the text within
    // 1 pt of where Music had it, 0.2 to 0.4 pt on average (rms), except one
    // frame whose timestamp is out of step with the rest (1.7 pt).
    //
    // So it's a plain marquee, holding 3 s and then scrolling at 30 pt/s,
    // whose whole loop, hold and scroll together, runs through
    // UnitCurve.easeInOut, the same curve as Core Animation's. The hold
    // stretches to about 4 s, longer for a longer line (4.2 s for one that
    // barely overflows the row on an SE, 3.9 s under Display Zoom, 5.8 s with
    // 600 pt to travel); the scroll sets off at a good pace, is fastest at the
    // middle of the loop, 52 pt/s, and eases into the stop as the loop ends.
    private static let hold: TimeInterval = 3
    private static let pointsPerSecond: CGFloat = 30
    // 32 pt from the end of the text to its repeat: set in the same code, and
    // 32.1 to 32.2 pt on the recording, through SF Pro's own side bearings.
    // Fades 20 pt wide at each edge, as the recording shows Music's: straight
    // ramps 18.5 to 20.3 pt wide. Apple's 26.1 code was read as setting 24;
    // this matches the phone. Kept in points, though the row's title is 17 pt
    // and Music's 20.
    private static let gap: CGFloat = 32
    private static let fade: CGFloat = 20

    private var scrolls: Bool { !reduceMotion && textWidth > boxWidth + 0.5 }

    var body: some View {
        // The resting copy sizes the line: its full width, one line tall. It
        // is what shows when the text fits, and what truncates under Reduce
        // Motion.
        text
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .opacity(scrolls ? 0 : 1)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { boxWidth = $0 }
            .background(alignment: .leading) {
                text
                    .fixedSize()
                    .hidden()
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { textWidth = $0 }
            }
            .overlay(alignment: .leading) {
                if scrolls {
                    // Paused in the background: the keepalive keeps this
                    // process running there, and nobody can see the line.
                    TimelineView(.animation(paused: scenePhase == .background)) { timeline in
                        let travel = textWidth + Self.gap
                        let x = offset(at: timeline.date, travel: travel)
                        HStack(spacing: Self.gap) {
                            text
                            text
                        }
                        .accessibilityHidden(true)
                        .fixedSize()
                        .offset(x: -x)
                        .frame(width: boxWidth, alignment: .leading)
                        // `leading` is 0 at rest and while the repeat
                        // arrives, so a first letter is faded only as it
                        // leaves.
                        .mask { FadedEdges(width: Self.fade, leading: leadingFade(x: x, travel: travel)) }
                    }
                }
            }
            // How far this line travels, so the lines beside it can share
            // its loop.
            .preference(key: Travel.self, value: scrolls ? textWidth + Self.gap : 0)
            // Read once, as the text, however many copies are on screen.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label ?? text)
    }

    /// How far the line has scrolled: the plain marquee's position at the
    /// loop's eased time, held where this line runs out. Each loop starts with
    /// its hold, as Music's does after a song changes.
    private func offset(at date: Date, travel: CGFloat) -> CGFloat {
        let loop = Self.hold + Double(max(travel, loopTravel) / Self.pointsPerSecond)
        let t = date.timeIntervalSince(since).truncatingRemainder(dividingBy: loop)
        let eased = loop * UnitCurve.easeInOut.value(at: t / loop)
        return min(travel, CGFloat(max(0, eased - Self.hold)) * Self.pointsPerSecond)
    }

    /// How strongly the leading edge fades: growing over the first `fade` of
    /// the scroll, so the line sets off from a crisp start, then held only
    /// while the copy that's leaving can still be under it. Music's fade is
    /// fixed in a margin short of where the title rests (its MarqueeView lays
    /// the text out at `fadeEdgeInsets.left`), so its repeat eases into place
    /// unfaded. This row has no margin, so the fade switches off when the
    /// repeat is (gap + fade) / 2 from its place. The leaving copy is past the
    /// edge by then and the repeat not yet under the fade, so only the gap is
    /// there and nothing on screen changes. Needs `gap` wider than `fade`.
    private func leadingFade(x: CGFloat, travel: CGFloat) -> CGFloat {
        x < travel - (Self.gap + Self.fade) / 2 ? min(1, x / Self.fade) : 0
    }

    /// The farthest any of the lines travels in a loop.
    struct Travel: PreferenceKey {
        static let defaultValue: CGFloat = 0
        static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
            value = max(value, nextValue())
        }
    }
}

/// A mask, opaque in the middle, that fades to nothing over `width` at each
/// end in a straight ramp. `leading` sets how strongly the leading end
/// fades, from 0 for not at all to 1 for all the way.
private struct FadedEdges: View {
    let width: CGFloat
    var leading: Double = 1

    var body: some View {
        HStack(spacing: 0) {
            LinearGradient(colors: [.black.opacity(1 - leading), .black], startPoint: .leading, endPoint: .trailing)
                .frame(width: width)
            Rectangle()
            LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: width)
        }
    }
}

/// What's playing, as the first thing on the screen.
///
/// Shaped like the Apple Account row at the top of Settings, with artwork, a bold
/// line and a secondary line, because that is the pattern iOS already uses for
/// the one thing a grouped list is about. A bigger card with a progress bar
/// was considered and passed over on 23 Sept 2026. Inside a settings-style
/// list it reads like another app's UI, and Ammy sends playback rather than
/// controlling it. It replaced the Status section's "Now Playing" row and
/// keeps that row's rule: what the device says is playing right now, whether
/// or not a session is running, and "Not Playing" (Control Center's wording,
/// which replaced "Nothing Playing" on 23 Sept 2026) whenever Ammy would send
/// nothing.
///
/// On 24 Sept 2026 the owner had its proportions matched to the Lock Screen's
/// Now Playing card: 57 pt artwork, title and artist on one line each and the
/// same size, scrolling when too long, the artwork as far from the section's
/// top and bottom as from its leading edge, with a corner concentric with the
/// section's. Each number below says where it came from: the owner's
/// screenshots, Apple's documentation, or both. Since 31 Oct 2026 the spacing
/// is the Lock Screen player's too: 14 pt from the artwork to the section's
/// edges and 12 pt to the text, which the owner chose over the list's own
/// after comparing both on the device ("i do like the lock screen spacing
/// vastly more"). The corner is the row's own, as concentric with the section
/// as the gaps allow.
private struct NowPlayingRow: View {
    @ObservedObject var monitor: NowPlayingMonitor
    @Environment(\.displayScale) private var displayScale

    /// The Lock Screen's Now Playing artwork, which is a constant there too.
    /// Apple's player sets its frame to a literal 57 x 57 pt
    /// (-[MRULockscreenView layoutSubviews] in MediaControls.framework, as
    /// decompiled from iOS 17.6.1, with the same structure in 18.2 and 26.1),
    /// reading neither text size, screen width nor device. The owner's SE
    /// screenshots agree: 56.8 pt on 24 Sept 2026, and 57.0 on iOS 27.2 at both
    /// the smallest and the largest standard text size. Apple documents none
    /// of it; re-measure after a major iOS release.
    private static let side: CGFloat = 57

    /// An iOS 26 grouped section's corner radius. Measured, not documented:
    /// 26.35 pt on the owner's SE, and 26.3 and 26.4 pt on two sections of a
    /// 16 Pro Max, each by fitting Apple's continuous-corner curve. No API
    /// reports it, and a List cell doesn't offer its shape to
    /// ConcentricRectangle (Apple Developer Forums thread 798726), so it's
    /// written down here.
    private static let sectionCorner: CGFloat = 26

    /// How far the artwork actually is from its cell's leading and top
    /// edges, for the corner. No API reports either, so both are measured: the
    /// side as the artwork's leading edge less the cell's, the top as half the
    /// cell's height beyond the artwork, which the row centres, because a
    /// height doesn't move when the list scrolls. With the Lock Screen spacing
    /// both come out 14; the top is larger only when the text outgrows the
    /// artwork. The starting values are that expectation, replaced as soon as
    /// the row is measured.
    @State private var sideInset: CGFloat = 14
    @State private var topInset: CGFloat = 14
    @State private var artworkX: CGFloat?
    @State private var cellX: CGFloat?
    @State private var cellHeight: CGFloat?

    /// The Lock Screen player's own spacing, the row's since 31 Oct 2026.
    /// -[MRULockscreenViewController viewDidLoad] sets the player's content
    /// insets to 14 pt on every side, and -[MRULockscreenView layoutSubviews]
    /// puts the artwork at their top-left and starts the text 57 + 12 pt in
    /// (MediaControls.framework, decompiled from iOS 17.6.1). 14 pt is also
    /// the HIG's documented Lock Screen margin for Live Activities.
    private static let lockScreenInset: CGFloat = 14
    private static let lockScreenGap: CGFloat = 12

    /// The list's own insets around the row, padding aside: where it put the
    /// row less where the cell starts, and half the cell's height beyond the
    /// row. A List won't give a row the Lock Screen's numbers directly, so the
    /// row pads by the difference from these: 20 pt at the side and 15 at the
    /// top on the owner's SE on iOS 27.2, so -6 and -1. The side can't move
    /// with that padding, because the list puts the row at its own inset, however wide
    /// the row is. The top can be misread. The two heights come from different
    /// views at different moments, so while either is changing their
    /// difference is wrong, and a wrong value moves the padding. Build 139 read
    /// it at every change, but only while that build's temporary switch was
    /// off, and on every other flip on kept a 14 from mid-change, leaving the
    /// card 87 pt tall instead of 85 (the owner's screen recording, 31 Oct
    /// 2026). So it's read only once nothing has moved for a moment
    /// (`settleListTop`). The owner's SE on 27.2 gives the starting guesses.
    @State private var listSide: CGFloat = 20
    @State private var listTop: CGFloat = 15
    @State private var rowX: CGFloat?
    @State private var rowHeight: CGFloat?
    @State private var listTopCheck: Task<Void, Never>?

    /// As concentric with the section as the gaps allow. With equal gaps that
    /// is the section's radius less the gap, Apple's own definition ("the
    /// container shape's corner radius minus the distance between corners",
    /// ConcentricRectangle's Edge.Corner.Style docs). With unequal gaps no
    /// radius is exactly concentric, so this takes the one whose centre is
    /// nearest the section corner's: the radius less the average of the two
    /// gaps. With the Lock Screen's 14 pt on both, 26 - 14 = 12 pt.
    ///
    /// Never below `minimumCorner`, the same guard Apple's
    /// `.concentric(minimum:)` offers, so a device with unusually large gaps
    /// gets a softer corner rather than a square one. GUESS: 6, the smallest
    /// value any iPhone measured so far has produced.
    private var corner: CGFloat {
        max(Self.minimumCorner, Self.sectionCorner - (sideInset + topInset) / 2)
    }
    private static let minimumCorner: CGFloat = 6

    /// The ranges a measured gap has to fall in to be believed. Anything
    /// outside means the measurement went wrong, and the last good value
    /// stays. GUESS: iPhones' lists measure 16 or 20 at the side and about 15
    /// at the top, and the artwork 14 on both; these leave room for iPad,
    /// Display Zoom and large text without letting a broken read through.
    private static let plausibleSide: ClosedRange<CGFloat> = 8...40
    private static let plausibleTop: ClosedRange<CGFloat> = 4...60

    /// The cover shrunk to exactly the pixels it's drawn at, and which cover
    /// it was made from, so a new track never shows the last one's. The cover
    /// itself is kept and not its ObjectIdentifier, because a cover that has
    /// been freed can leave its identifier to the next one.
    @State private var thumbnail: (source: UIImage, image: UIImage)?

    /// The title and artist loop together, as Music's do: from one start, the
    /// moment the song changed, and over one loop, as long as the line that
    /// travels farther needs (MarqueeLine.Travel).
    @State private var linesSince = Date()
    @State private var loopTravel: CGFloat = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    /// Music's slide when the song changes, the owner's request of Dec 17,
    /// 2026 ("same slide animation as apple music when a song changes"),
    /// measured from their two screen recordings of Music's mini player that
    /// day, on an iPhone SE with iOS 27.2 or later (design library,
    /// apple/ios-music-mini-player-song-change). In the second they skipped
    /// with AirPods, so no touch moved the player, at both of its widths.
    /// The title and artist leave toward the leading edge as the new ones come
    /// in from the trailing edge, together, by the whole width of the text's
    /// column: 185 pt in the wide player and 91 pt in the narrow one. A step
    /// back to the song before goes the other way (`linesTransition`). The cover
    /// changes at once. The second recording's 13 changes, at both widths
    /// alike, fit one spring released from rest, 44.5 rad/s with a damping
    /// ratio of 0.80. It passes its place by 1.5% of the distance at 0.12 s
    /// and has settled by 0.2 s. The first recording, skipped by touching the
    /// player, gave 43.8 rad/s from four changes. None of SwiftUI's named
    /// springs has these numbers. .smooth, .snappy and .bouncy default to
    /// 0.5 s, and .interactiveSpring, at 0.15 s, damps at 0.86, which
    /// overshoots a third as far.
    private static let songChange = Animation.spring(duration: 0.141, bounce: 0.2)

    /// Music's change of song with Reduce Motion on, from the second
    /// recording: the lines stay where they are, the old ones fading out as
    /// the new ones fade in, and the cover changes at once. Nine changes, at
    /// both widths, fit ease-in-ease-out over 0.23 to 0.25 s each, and their
    /// median, 0.235 s, fits all nine within 0.8% (rms). The best straight
    /// line is off by 3.6%.
    private static let songFade = Animation.easeInOut(duration: 0.235)

    /// How far the text's column fades at each end. Music's column stays put
    /// while its lines slide and fades over its last 8 pt at either end, so a
    /// line fades as it passes either edge. Measured from the second
    /// recording as straight ramps, 8.1, 8.2 and 8.6 pt wide at three of the
    /// ends, and 9.6 pt at the wide player's trailing end, whose fit is the
    /// noisiest. Its text rests just past the leading ramp, so nothing at
    /// rest is faded.
    /// Here the leading ramp falls inside the 12 pt gap before the text, and
    /// the trailing ramp past the end of the lines, for the same reason.
    private static let edgeFade: CGFloat = 8

    /// What the lines show: what's playing, one update late. SwiftUI can
    /// take a leaving view's transition from the last update that drew it,
    /// so in the update where a new song arrives, the old lines are drawn
    /// once more, facing the way the new song slides (`linesTransition`),
    /// and they leave that way in the next.
    @State private var shown: Lines

    init(monitor: NowPlayingMonitor) {
        self.monitor = monitor
        _shown = State(initialValue: Self.makeLines(for: monitor))
    }

    /// The change of song: a slide, a fade with Reduce Motion on, and
    /// nothing in the background, where the lines change in place because
    /// the keepalive keeps the app running there, nobody can see the row,
    /// and the marquee pauses as well.
    private var songChangeAnimation: Animation? {
        if scenePhase == .background {
            nil
        } else {
            reduceMotion ? Self.songFade : Self.songChange
        }
    }

    /// Two moves rather than SwiftUI's push, which fades the whole line as
    /// it moves. Music's lines fade only where they pass the column's ends
    /// (`edgeFade`). Toward the leading edge for the next song, and toward
    /// the trailing edge for a step back to the one before
    /// (NowPlayingMonitor.steppedBack). With Reduce Motion on, a fade in
    /// place.
    private var linesTransition: AnyTransition {
        if reduceMotion {
            .opacity
        } else if monitor.steppedBack {
            .asymmetric(insertion: .move(edge: .leading), removal: .move(edge: .trailing))
        } else {
            .asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading))
        }
    }

    var body: some View {
        // No spacing: the Lock Screen's 12 pt between the artwork and the
        // text is inside the text's column, whose ends fade the slide.
        HStack(spacing: 0) {
            // The artwork, or the empty square, rounded and edged at its own
            // size, then centred in the square it's given, so a cover that
            // isn't square keeps its whole picture and its own rounded
            // corners.
            artwork
                .frame(width: Self.side, height: Self.side)
                .accessibilityHidden(true)
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minX } action: {
                    artworkX = $0
                    measureInsets()
                }

            // The text always has the room of a title line and an artist line.
            // A lone "Not Playing" is centred vertically in that room, the way
            // Control Center centres it where the song and artist would be, and
            // the row keeps its height when music starts or stops.
            ZStack(alignment: .leading) {
                lines(Lines(title: "Title", subtitle: "Artist"))
                    .hidden()
                    .accessibilityHidden(true)
                lines(shown)
                    // The 12 pt gap is part of what moves, so the slide
                    // travels the gap and the column together, and a leaving
                    // line has cleared the artwork's edge when it goes, as
                    // Music's text has cleared the cover's. So is the
                    // column's trailing ramp, past the end of the lines, so
                    // the slide travels the column's whole width, as Music's
                    // does.
                    .padding(.leading, Self.lockScreenGap)
                    .padding(.trailing, Self.edgeFade)
                    .id(shown.edition)
                    .transition(linesTransition)
            }
            .mask { FadedEdges(width: Self.edgeFade) }
            // The column reaches past the lines into the row's margin by its
            // trailing ramp, so the lines keep the width they had.
            .padding(.trailing, -Self.edgeFade)
            // Only a change from one song straight to another slides.
            // Starting, pausing and stopping also change whether there's a
            // song at all, and the modifier nearer the lines decides, so those
            // change the lines in place, as before: Music's mini player keeps
            // a paused song on screen and has no slide for them to copy.
            .animation(nil, value: shown.edition.isEmpty)
            .animation(songChangeAnimation, value: shown.edition)
            .onPreferenceChange(MarqueeLine.Travel.self) { loopTravel = $0 }
            .onChange(of: nowPlaying) { _, playing in shown = playing }
            .onChange(of: shown.edition) { old, new in
                linesSince = Date()
                guard !old.isEmpty, !new.isEmpty, scenePhase != .background else { return }
                let back = monitor.steppedBack
                LogFile.write(reduceMotion
                    ? "[screen] Now Playing faded to the \(back ? "previous" : "next", privacy: .public) song, because Reduce Motion is on"
                    : back ? "[screen] Now Playing slid back to the previous song" : "[screen] Now Playing slid to the next song")
            }
        }
        // The Lock Screen's 14 pt is the list's own inset moved by the
        // difference: padding that's negative where the list's is wider. The
        // trailing side takes the leading side's difference, the list's margins
        // being the same on both sides.
        .padding(.horizontal, Self.lockScreenInset - listSide)
        .padding(.vertical, Self.lockScreenInset - listTop)
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minX } action: {
            rowX = $0
            measureInsets()
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
            rowHeight = $0
            measureInsets()
        }
        .accessibilityElement(children: .combine)
        // No listRowInsets here. Build 134 asked for zero on the vertical edges
        // and added 20 pt of padding, and the owner's SE on iOS 27.2 showed
        // 35 pt above and below the artwork: the list's own 15 plus the 20, so
        // the zero never took effect.
        // The system's own cell colour, supplied here only so the cell can be
        // measured; this row isn't tappable, so there's no pressed state to
        // lose.
        .listRowBackground(
            Color(uiColor: .secondarySystemGroupedBackground)
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minX } action: {
                    cellX = $0
                    measureInsets()
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                    cellHeight = $0
                    measureInsets()
                }
        )
        .task(id: ArtworkKey(source: monitor.artworkImage.map(ObjectIdentifier.init), scale: displayScale)) {
            makeThumbnail()
        }
    }

    private func measureInsets() {
        guard let cellX, let cellHeight else { return }
        if let artworkX {
            let leading = artworkX - cellX
            if Self.plausibleSide.contains(leading), abs(leading - sideInset) > 0.25 {
                sideInset = leading
            }
        }
        let top = (cellHeight - Self.side) / 2
        if Self.plausibleTop.contains(top), abs(top - topInset) > 0.25 {
            topInset = top
        }
        if let rowX {
            let leading = rowX - cellX
            if Self.plausibleSide.contains(leading), abs(leading - listSide) > 0.25 {
                listSide = leading
            }
        }
        if let rowHeight, abs((cellHeight - rowHeight) / 2 - listTop) > 0.25 {
            settleListTop()
        }
    }

    /// Reads the list's top inset once the row and its cell have both stopped
    /// changing: a moment after the last change, so a half-finished resize is
    /// never taken for the inset. A further change restarts the wait.
    private func settleListTop() {
        listTopCheck?.cancel()
        listTopCheck = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled, let cellHeight, let rowHeight else { return }
            let top = (cellHeight - rowHeight) / 2
            if Self.plausibleTop.contains(top), abs(top - listTop) > 0.25 {
                listTop = top
            }
        }
    }

    private struct ArtworkKey: Hashable {
        let source: ObjectIdentifier?
        let scale: CGFloat
    }

    private func makeThumbnail() {
        guard let source = monitor.artworkImage, let jpeg = monitor.track?.artworkJPEG else {
            thumbnail = nil
            return
        }
        if let image = Self.downsample(jpeg, toPixels: Self.side * displayScale, scale: displayScale) {
            thumbnail = (source, image)
        } else {
            thumbnail = nil
            LogFile.write("[artwork] couldn't downsample the cover, so Now Playing draws the full-size one")
        }
    }

    /// Apple's documented way to shrink an image for display, from WWDC 2018
    /// session 219, "Image and Graphics Best Practices": decode it straight to
    /// the pixel size it's drawn at with ImageIO, rather than handing a large
    /// image to a view to shrink as it draws. The options are the session's
    /// own. Asked of this row's old path, Core Animation shrinks a 512 px cover
    /// to 114 px on an SE with its default linear filter, which samples a few
    /// source pixels per output pixel. That causes the grainy look. Whether the Lock
    /// Screen does it this way is not documented; it's what Apple tells apps
    /// to do.
    private static func downsample(_ data: Data, toPixels pixels: CGFloat, scale: CGFloat) -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: pixels,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image, scale: scale, orientation: .up)
    }

    /// Both lines loop from `linesSince`, so a new track by the same artist
    /// doesn't leave the artist line mid-scroll beside a title that has
    /// started again from rest, and over `loopTravel`, so they stay together.
    private func lines(_ content: Lines) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            // An explicit track gets Music's E after a space, in the title's
            // own colour, the way the Lock Screen's player shows it. Small
            // symbol scale is what makes it line up like theirs.
            //   Measured, the owner's Lock Screen and Control Center
            //   screenshots, 24 Sept 2026: their E is exactly cap height, top
            //   on the cap line and bottom on the baseline. Build 101's, at
            //   the default medium scale, was 1.29x cap height and overhung
            //   both.
            //   Documented, HIG "SF Symbols": "Each symbol is also available
            //   in three scales: small, medium (the default), and large. The
            //   scales are defined relative to the cap height of the San
            //   Francisco system font." Its figure shows the small scale
            //   touching both the cap line and the baseline, and medium
            //   extending slightly past each.
            //   Not documented: whether imageScale reaches a symbol embedded
            //   in Text. Its doc says only "images within the view". If the
            //   E still overhangs on a device, that's the answer.
            MarqueeLine(
                text: (content.explicit ? Text("\(content.title) \(Image(systemName: "e.square.fill"))") : Text(content.title))
                    .font(.headline),
                since: linesSince,
                loopTravel: loopTravel,
                label: content.explicit ? Text("\(content.title), Explicit") : nil)
                .imageScale(.small)
            // The same size as the title, lighter and secondary. Measured: the
            // Lock Screen draws both lines at 17 pt (cap height 12 pt on each)
            // and Control Center both at about 14, the hierarchy shown by
            // weight and colour rather than size. Documented, HIG
            // "Typography": Headline is 17 pt Semibold and Body 17 pt Regular
            // at the default Dynamic Type size, the same pair.
            if let subtitle = content.subtitle {
                MarqueeLine(
                    text: Text(subtitle)
                        .font(.body)
                        // In a list's rows `.secondary` ignores Increase
                        // Contrast, and this follows it.
                        .foregroundStyle(Color.secondary),
                    since: linesSince,
                    loopTravel: loopTravel)
            }
        }
    }

    @ViewBuilder private var artwork: some View {
        if playing, let image = monitor.artworkImage {
            // The downsampled copy when it belongs to this cover, drawn at its
            // own size; the full one only until that's ready, or if it failed.
            let current = thumbnail.flatMap { $0.source === image ? $0.image : nil }
            // Fitted, not cropped: a cover that isn't square shows all of
            // itself, centred in the square. Measured on the owner's Lock
            // Screen, 24 Sept 2026: a portrait cover drawn 49 x 57 pt, full
            // height, centred, rounded at its own corners, nothing behind it.
            Image(uiImage: current ?? image)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
                // One physical pixel in the system separator colour, so a cover
                // the colour of the row still has an edge. GUESS: Apple doesn't
                // document the stroke Music draws on artwork; this is iOS's
                // documented hairline, the one between list rows, applied to it.
                .overlay {
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .strokeBorder(Color(uiColor: .separator), lineWidth: 1 / displayScale)
                }
        } else {
            // Nothing playing: a plain grey square, no symbol, as the owner
            // asked on 24 Sept 2026. It's distinct from the cell on its own,
            // so it needs no hairline.
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(Self.emptyFill)
        }
    }

    /// The empty square's colour: the system's own, not a value copied in.
    ///
    /// Apple names no colour for it. Measured, Apple's iPhone User Guide
    /// ("Use and customize Control Center", iOS 26): Control Center shows Not
    /// Playing as an empty rounded square with no symbol, in the same
    /// translucent glass as the AirPlay button's platter, a vibrant material
    /// fill that can't be drawn on an opaque list cell. Apple's iOS 26 UI kit
    /// has no empty state to read, and the Lock Screen shows no player at all.
    /// Documented, UIColor: tertiarySystemFill is for "large shapes, such as
    /// input fields, search bars, or buttons", and like Control Center's it
    /// lets the background show through. The owner chose it on 24 Sept 2026.
    private static let emptyFill = Color(uiColor: .tertiarySystemFill)

    /// Something Ammy would send right now.
    private var playing: Bool { !nowPlaying.edition.isEmpty }

    /// What the lines say, and which song that is.
    private struct Lines: Equatable {
        /// Which edition of which song the lines show (Track.edition), empty
        /// for none. It's the lines' identity, so a new one slides in and
        /// both lines restart together on it. Moving between a song's clean
        /// and explicit editions adds or takes away the title's E, which
        /// changes its width and can change the loop both lines share.
        /// Without a new start, the lines would jump partway through a
        /// scroll.
        var edition = ""
        var title: String
        var subtitle: String?
        var explicit = false
    }

    /// What's playing, for the lines.
    private var nowPlaying: Lines { Self.makeLines(for: monitor) }

    private static func makeLines(for monitor: NowPlayingMonitor) -> Lines {
        // The access prompt at the top says why; this row only says what it sees.
        guard monitor.authorized else { return Lines(title: "Not Available") }
        // Control Center's words for the same moment.
        guard monitor.isPlaying, let track = monitor.track else { return Lines(title: "Not Playing") }
        return Lines(edition: track.edition, title: track.title,
                     subtitle: track.artist, explicit: track.explicit)
    }
}

extension CGFloat {
    /// The room between the two lines of a list row, such as a title and the
    /// line under it, or a field's label and its value. It's the room between
    /// the two lines of Settings' rows in Screen Time. Measured, since the
    /// system exposes no value for it, in iOS 27.2 on the SE (look audit of
    /// Dec 16, 2026).
    static let rowLineGap: CGFloat = 4
}

extension OpenURLAction {
    /// Opens Ammy's page in the Settings app.
    func appSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { self(url) }
    }
}

extension View {
    /// Touch and hold offers Copy, which takes the row's whole text (HIG,
    /// Labels). A menu rather than `.textSelection`, which picks only the
    /// word under the finger. On a Label in a list that gave no Copy at the
    /// usual text size and cut the text off at the accessibility sizes (iOS
    /// 27.2, lab run 52005847658).
    func copyMenu(_ text: String, for part: LogMessage) -> some View {
        contextMenu {
            Button("Copy", systemImage: "document.on.document") {
                UIPasteboard.general.string = text
                LogFile.write("[screen] Copy pressed for \(part)")
            }
        }
    }
}

/// What a notice at the top of the screen says: its title, and the words
/// under it.
private struct NoticeText: View {
    let title: String
    let detail: String

    // The list's own room above and below, as Settings' two-line rows have.
    // Until Dec 22, 2026, 2 pt more above and below made this row 4 pt taller
    // than theirs (look audit of Dec 16, 2026, A2).
    var body: some View {
        VStack(alignment: .leading, spacing: .rowLineGap) {
            Text(title)
                .font(.headline)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(Color.secondary)
        }
    }
}

/// Asks for Media & Apple Music access, at the top of the screen, for as long
/// as Ammy doesn't have it. It replaced the Status section's "Media Access"
/// row on Sept 24, 2026. A row reading "Not Granted" stated the problem one
/// section down, and offered no way to fix it. With access granted this isn't
/// shown at all.
///
/// "Media & Apple Music" is the permission's name in Settings, so the words
/// match what the person will look for there.
private struct MediaAccessPrompt: View {
    @ObservedObject var monitor: NowPlayingMonitor
    @Environment(\.openURL) private var openURL

    var body: some View {
        Section {
            NoticeText(title: "Allow Access to Media & Apple Music", detail: detail)

            switch monitor.access {
            // Never asked: the system's own question is the right one to show.
            case .notDetermined:
                // Continue, not Allow. The screen before the system's question
                // gets one button with a term like Continue (HIG, Privacy).
                Button("Continue") {
                    Task { await monitor.start() }
                    LogFile.write("[screen] Continue pressed")
                }
            // Refused: iOS won't ask twice, so the only way is Settings.
            case .denied:
                Button("Open Settings") {
                    openURL.appSettings()
                    LogFile.write("[screen] Open Settings pressed")
                }
            // Restricted (Screen Time or a profile) has nothing to offer here,
            // and neither does a status added after this was written.
            default:
                EmptyView()
            }
        }
    }

    private var detail: String {
        switch monitor.access {
        case .restricted:
            return "Access is restricted on this device, so Ammy can’t see what’s playing."
        default:
            return "Ammy needs it to see what’s playing."
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var controller: PresenceController
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.openURL) private var openURL

    /// Set to the address Ammy *would* use when the typed one has no scheme.
    /// Non-nil puts the confirmation in front of the person rather than editing
    /// their text without telling them.
    @State private var schemeToConfirm: String?

    /// What the Address field has, so that an address typed or scanned and not
    /// started yet is still there after iOS has ended Ammy in the background.
    /// The key isn't kept, because it belongs in the Keychain.
    @SceneStorage("typedEndpoint") private var typedEndpoint: String?

    /// The QR code scanner is up, for an endpoint and key shown as a code.
    @State private var scanning = false

    /// The field that the keyboard is typing into.
    @FocusState private var editedField: Field?

    private enum Field { case url, key }

    /// Ties the glass surfaces together so they morph into one another rather
    /// than fading. See the bar below for what the two IDs mean.
    @Namespace private var glass

    /// What the window already reserves at the bottom edge, 34pt for a home
    /// indicator or 0 on a home-button phone, and never the keyboard. Measured
    /// from outside the bottom bar, because the bar extends the safe area it
    /// is in and so cannot measure it from within itself. See the padding at
    /// the foot of the bar.
    @State private var bottomSafeArea: CGFloat = 0

    /// The same edge with the keyboard counted: the keyboard's height while
    /// it is up, otherwise the same as `bottomSafeArea`. Only compared with
    /// it, to know whether the keyboard is up.
    @State private var bottomWithKeyboard: CGFloat = 0

    /// The on-screen keyboard (or a hardware keyboard's bar) is raising the
    /// bottom of the safe area, so the bar is on the keyboard's top edge,
    /// with no home-indicator zone beneath it to reach into.
    private var keyboardUp: Bool { bottomWithKeyboard > bottomSafeArea + 1 }

    /// An iPhone on its side, the only window that iOS gives the compact
    /// height. The width can't tell, because a Pro Max has an iPad's regular
    /// width there.
    private var onItsSide: Bool { verticalSizeClass == .compact }

    /// The keyboard covers the bar on an iPhone's side, as it covers the wide
    /// button on iOS's own sign-in page. An SE has 169 pt over the keyboard
    /// there, and the bar would take 92 of them from the field being edited.
    private var keyboardCoversBar: Bool { onItsSide }

    /// The bar is on the keyboard's top edge, where it goes upright.
    private var barOnKeyboard: Bool { keyboardUp && !keyboardCoversBar }

    /// The page is drawing the bar itself, from the moment it starts to give
    /// way to History until it is back and settled. A bar on the stack
    /// outlives the pages under it, so it would be drawn over History; instead,
    /// for the slides, the page draws an identical one that goes with it
    /// and under History, as the bar did when it was the Form's.
    @State private var barOnPage = false

    /// The bar's own height. A stack doesn't pass its bar's inset down to the
    /// lists inside it (FB23732628, Apple Developer Forums thread 837946), so
    /// the page is given it again, in UIKit's safe area (`barRoom`), and the
    /// list keeps its own room below the last row on top of that, as it did
    /// when the bar was the Form's. Content margins (builds 150 to 156)
    /// replaced that room instead of adding to it. History ended 16 pt above
    /// the button, where the bar on the Form leaves 36 in the simulator.
    @State private var barHeight: CGFloat = 0

    /// The buttons' height without the gaps around them, which change with the
    /// keyboard. So with the keyboard up it grows only when Restart comes up
    /// over Stop, at the accessibility text sizes.
    @State private var buttonsHeight: CGFloat = 0

    /// What the page is told the bar takes (`BarRoom`): from what the window
    /// reserves at the bottom up to the bar's top edge, the keyboard included
    /// while it's up, since the bar is then on top of it. So the page's
    /// safe area ends where the bar begins, with the keyboard up or down.
    /// Where the keyboard covers the bar, it ends at the higher of the two.
    private var barRoom: CGFloat {
        let keyboard = max(0, bottomWithKeyboard - bottomSafeArea)
        return keyboardCoversBar ? max(keyboard, barHeight) : keyboard + barHeight
    }

    /// From the buttons' bottom edge to the true screen edge, with no keyboard:
    /// where iOS puts its own wide bottom button, the Continue on its Welcome
    /// and What's New sheets. Measured, since the system exposes no value for
    /// it: 38 pt on every iPhone, with a home indicator or without (iOS 27.0
    /// simulators and the owner's SE, 18 and 19 Nov 2026; design library,
    /// apple/ios-bottom-bar-widths). The owner's choice, 19 Nov 2026. Until
    /// build 208 this was 21, the floating tab bar's distance. The bar pads
    /// by this less `bottomSafeArea`, so the total is the same on every
    /// phone whatever the window reserves.
    private static let edgeGap: CGFloat = 38

    /// From each side of the screen to the buttons, with no keyboard: the
    /// same wide button's 38 pt, measured with `edgeGap` (21, the tab bar's,
    /// until build 208). With two buttons it's the pair that spans this
    /// width.
    private static let sideGap: CGFloat = 38

    /// The same with the keyboard up: the width the bar had until build 208,
    /// 21 pt from each side, as a floating tab bar is placed. The owner's choice,
    /// 19 Nov 2026, after seeing the narrower buttons over the keyboard:
    /// "let's make em the previous wider width when the keyboard is up".
    private static let keyboardSideGap: CGFloat = 21

    /// From the buttons' bottom edge to the keyboard's top while it's up.
    /// iOS's wide button has no place there (on its sign-in page the keyboard
    /// covers it), so this is what iOS does float above the keyboard: the
    /// bottom search bar of Settings and Contacts, 10 pt above it, its
    /// suggestions strip counted. Measured on iOS 27.0, as above; 21 until
    /// build 208.
    private static let keyboardGap: CGFloat = 10

    /// From the bar's top edge to the buttons while the keyboard is up. iOS
    /// scrolls the field being edited down to that edge, and the blur starts
    /// about 30 pt above the buttons (`BlurStart`). With SwiftUI's own 16 pt,
    /// the lower half of the text being typed was blurred. Measured on an SE
    /// with iOS 27.2, since the system exposes no value for where its blur
    /// starts.
    private static let keyboardTopGap: CGFloat = 32

    /// How far over the bar the list ends its scroll to the field being edited.
    /// iOS 26's blur is taller and starts about 65 pt above the buttons,
    /// faintly (an SE with iOS 26.5). This room is the list's own, not a part
    /// of `barRoom`, because iOS 26 gives the list no tap from below the
    /// page's safe area. In there, it left Key without taps on an iPhone 17
    /// Pro.
    private var blurRoom: CGFloat {
        if #available(iOS 27.0, *) { 0 } else { barOnKeyboard ? 28 : 0 }
    }

    /// iOS's own wide Continue on an iPad and on an iPhone's side. Measured,
    /// since the system exposes no value for it: on an iPad Air 11 from News'
    /// welcome sheet, 624 pt wide (look audit of Dec 16, 2026, A5), and on the
    /// sides of an SE and a Pro Max from What's New in Shortcuts (Albums' lab
    /// run 52822229739, Dec 30, 2026), all in iOS 27.2.
    private static let continueWidth: CGFloat = 326

    /// The buttons' widest, or nil where they span the gaps above, as
    /// Continue does on an upright iPhone. The gaps would make them 744 pt on
    /// an iPad and 591 on an SE's side. At the accessibility text sizes they
    /// do span them on an iPhone's side, because half of 326 pt is too narrow
    /// for the word Restart (`arranged`).
    private var widest: CGFloat? {
        if onItsSide { return typeSize.isAccessibilitySize ? nil : Self.continueWidth }
        return horizontalSizeClass == .regular ? Self.continueWidth : nil
    }

    /// The fields no longer match what is actually being sent, and there is a
    /// session for that to matter to. Both halves are the controller's to know
    /// now; the view only decides that the bar depends on the pair.
    private var isEdited: Bool { controller.isRunning && controller.configChanged }

    /// Which of the bar's buttons show, and Start's title, for the glass row
    /// and for its copy for VoiceOver, which have to match. Stop shows while a
    /// session runs. Start shows while none does, and Restart while edited.
    private var showsStop: Bool { controller.isRunning }
    private var showsPrimary: Bool { !controller.isRunning || isEdited }
    private var primaryTitle: LocalizedStringResource { controller.isRunning ? "Restart" : "Start" }
    /// The room between the bar's two buttons, in the glass row and its copy.
    private static let buttonGap: CGFloat = 8

    /// The bar's buttons in their places, for the glass row and for its copy.
    /// Stop is beside Restart. At the accessibility text sizes half the bar is
    /// too narrow for the word Restart, so Restart is above Stop, because the
    /// default button is at the top of a stack (HIG, Alerts). Stop then stays
    /// in its place when Restart comes up. On an iPhone's side they stay
    /// side by side, because a stack would take 248 of an SE's 375 pt.
    private func arranged(@ViewBuilder stop: () -> some View, @ViewBuilder primary: () -> some View) -> some View {
        let stacked = typeSize.isAccessibilitySize && !onItsSide
        let layout = stacked
            ? AnyLayout(VStackLayout(spacing: Self.buttonGap))
            : AnyLayout(HStackLayout(spacing: Self.buttonGap))
        return layout {
            if showsStop, !stacked { stop() }
            if showsPrimary { primary() }
            if showsStop, stacked { stop() }
        }
    }

    /// A key is optional. Ammy will post to something that doesn't ask
    /// for one, so only the address is required before starting.
    private var canAutoStart: Bool {
        !controller.endpoint.isEmpty
    }

    /// What the screen shows and what the fields hold, one line each, for the
    /// log file. The names are the screen's own.
    private var recorded: [LogMessage] {
        let buttons = controller.isRunning
            ? (isEdited ? "Stop and Restart" : "Stop")
            : (canAutoStart ? "Start" : "Start, disabled")
        // The address the alert offers is the person's, so it's private.
        let https: LogMessage = schemeToConfirm.map { address -> LogMessage in "shown, for \(address)" } ?? "not shown"
        return [
            "Status = \(controller.linkStatus, privacy: .public)\(controller.resolving ? " with a spinner" : "", privacy: .public)",
            "Buttons = \(buttons, privacy: .public)",
            "Access prompt = \(controller.monitor.authorized ? "not shown" : "shown", privacy: .public)",
            "Connection Failed row = \(controller.failedStart?.summary ?? "not shown", privacy: .public)",
            "Connection Failed alert = \(controller.pendingFailure?.summary ?? "not shown", privacy: .public)",
            "Line under Address = \(controller.addressProblem?.summary ?? "not shown", privacy: .public)",
            "Use HTTPS? = \(https)",
            "Fields = \(controller.configChanged ? "edited since the last Start" : "as the last Start saved them", privacy: .public)",
            "Height class = \(onItsSide ? "compact, an iPhone on its side" : "regular", privacy: .public)",
        ]
    }

    var body: some View {
        NavigationStack {
            page
                .safeAreaPadding(.bottom, blurRoom)
                // Rows blur and fade as they pass behind the buttons, as text
                // does behind the wide button of iOS's own welcome pages. iOS
                // 27's automatic style doesn't blur them. In the blur lab (run
                // 51877122053, iOS 27.2) it drew a strip behind these buttons,
                // with a line along its top.
                .scrollEdgeEffectStyle(.soft, for: .bottom)
                .modifier(UntitledPageTop())
                // The page's own copy of the bar, for its slides to History
                // and back: it goes with the page and under History, as the
                // bar did when it was the Form's. Fading the stack's bar
                // instead (builds 150 to 154) left a murky half-transparent
                // capsule over History, then the edge effect switching off.
                // It's laid out inside the page's safe area, which ends at
                // the bar's top (BarRoom, below), so it moves down by its
                // own height to be where the stack's bar is, or from the top
                // of a keyboard that covers the bar.
                .overlay(alignment: .bottom) {
                    if barOnPage { bar.offset(y: keyboardCoversBar ? barRoom : barHeight) }
                }
                // UIKit says when this page starts to give way to History and
                // when it has settled back. SwiftUI's onAppear and onDisappear
                // on History come after the slides. An overlay rather than a
                // background, to leave the list first among the page's views,
                // which is how UIKit has picked the scroll view a large title
                // follows.
                .overlay {
                    PageTransitions(willDisappear: { barOnPage = true },
                                    didAppear: { barOnPage = false })
                        .frame(width: 0, height: 0)
                }
                // The bar's room, given to the page in UIKit's own safe area
                // rather than SwiftUI's. The Form takes it from there as it
                // takes the home indicator's, and iOS receives it too.
                // Picture in Picture rests 10 pt above the bottom safe area
                // the page reports, so it floats above Start and Stop as it
                // does above a tab bar. `.safeAreaPadding` (builds 158 to
                // 201) gave the Form the same room inside SwiftUI only, and
                // PiP covered the bar (HISTORY.md, 18 Nov 2026).
                .overlay {
                    BarRoom(height: barRoom)
                        .frame(width: 0, height: 0)
                }
        }
        // safeAreaBar, not safeAreaInset. Both reserve the space, which
        // is what keeps the last row scrollable clear of the button
        // instead of permanently covered, as an overlay would. But the bar
        // also applies the scroll edge effect, in the soft style the Form
        // asks for above, so content blurs out as it passes underneath. That
        // is the whole reason no background is set here. A hard fill would be
        // doing badly what the system already does properly, and it is what
        // made the first attempt look stuck on rather than floating. On the
        // stack, the space it reserves doesn't reach the Form, so the page is
        // given it again: BarRoom, above.
        //
        // Start/Stop is here because it is the only control on this
        // screen anyone touches twice, and the only one that used to
        // scroll out of reach. The Form is what you set up once; this is
        // what you actually do.
        //
        // On the stack, not the Form, since 2 Nov 2026. A safeAreaBar on the
        // Form wraps it in the view that collects the scroll edge effect, and
        // that view stops UIKit handing the Form the large title's insets as it
        // collapses. They arrive a render late instead, and each one moves the
        // content, which collapses the title further, which triggers another.
        // The title snaps shut as a scroll down begins and the content jumps
        // ahead of the finger, 52 pt in one frame on iOS 26.5 and about 34 over
        // three on 27.0. On the stack, the edge effect is the same pixel for
        // pixel and UIKit updates the Form directly (CLAUDE.md, the large
        // title's jump). The page has had no title since Dec 30, 2026, so
        // nothing here can jump now. The bar stays on the stack, as in
        // Nuzzle.
        .safeAreaBar(edge: .bottom) {
            if !barOnPage {
                bar
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { barHeight = $0 }
            }
        }
        // Inside the two readings below, which still get the keyboard.
        .ignoresSafeArea(keyboardCoversBar ? .keyboard : [], edges: .bottom)
        // Attached after the stack's bottom bar, deliberately: `safeAreaBar`
        // extends the safe area of whatever it modifies, so a reading taken
        // inside the bar, or on the stack beneath it, is measuring the bar.
        // Out here it reports what the window reserves.
        //
        // Two readings, because the keyboard counts too. While it is up, this
        // one reads the keyboard's whole height (260 pt on an SE, 328 on a
        // 17e), and from build 77 to build 172 the bar's padding, edgeGap
        // minus it, took the bar 66 pt down behind the keyboard. Start, or
        // Stop and Restart, vanished while the Address or Key was being edited.
        // So this one only says whether the keyboard is up; the background
        // below ignores the keyboard and gives the home indicator's inset
        // alone. CLAUDE.md, "The bar went behind the keyboard", has the
        // measurements.
        //
        // onGeometryChange rather than a one-shot read of the key window, since
        // iPad rotates and Split View resizes; and rather than a GeometryReader,
        // which would take over the layout of everything inside it.
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.safeAreaInsets.bottom
        } action: { inset in
            bottomWithKeyboard = inset
            LogFile.write("[bar] bottom edge \(inset) pt with the keyboard counted, keyboard \(keyboardUp ? "up" : "down", privacy: .public)")
        }
        .background {
            Color.clear
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.safeAreaInsets.bottom
                } action: { inset in
                    bottomSafeArea = inset
                    LogFile.write("[bar] bottom edge \(inset) pt without the keyboard")
                }
                .ignoresSafeArea(.keyboard)
        }
        .task {
            // iOS also launches Ammy in the background, to run the Start
            // Sending action. The action alone decides then whether a session
            // starts, and the rest waits until someone opens Ammy.
            guard UIApplication.shared.applicationState != .background else {
                LogFile.write("[app] launched in the background, so no session starts by itself")
                return
            }
            await cameToFront()
        }
        .onChange(of: controller.endpoint) { _, address in typedEndpoint = address }
        // .task covers a cold launch; this covers coming back from the
        // background, which is the more common way of arriving at a notice
        // that has already fired. onChange never sees the initial value, so
        // both are needed.
        .onChange(of: scenePhase) { _, phase in
            // ScenePhase's own case names: active, inactive and background.
            LogFile.write("[app] \(phase)")
            // Log sharing sends when Ammy comes to the front and when it
            // leaves the screen, at most once an hour.
            if phase != .inactive { LogSharing.sendIfDue() }
            if phase == .active {
                SigningExpiry.log()
                Task { await cameToFront() }
            } else if phase == .background {
                // .background, not .inactive. Inactive also fires for Control
                // Centre, a pulled-down notification shade and an incoming
                // call banner, none of which means the alert has been
                // abandoned, and converting on those would take it away
                // while the person was still going to read it.
                controller.appDidEnterBackground()
            }
        }
        // Opening ammy://notify says this launch is about to be switched away
        // from, so any failure should arrive as a notification. Nothing else:
        // the app opens exactly as it would have otherwise.
        .onOpenURL { url in
            if url.host()?.lowercased() == "notify" || url.path().lowercased() == "/notify" {
                controller.suppressNextPopup()
            }
            LogFile.write("[app] opened \(url.absoluteString)")
        }
        // Every line of `recorded` goes in the log file when the screen
        // appears, and each line again whenever it changes, as in Tuner's
        // ContentView. The first call gets the first value as both old and new.
        .onChange(of: recorded, initial: true) { old, new in
            let first = old == new
            for (index, line) in new.enumerated() where first || line != old[index] {
                LogFile.write("[screen] \(line)")
            }
        }
        .alert(PushOutcome.failureTitle, isPresented: Binding(
            get: { controller.pendingFailure != nil },
            set: { if !$0 { controller.dismissFailure() } }
        ), presenting: controller.pendingFailure) { presented in
            // The alert appears with the session already ended. A trip through
            // Control Center or a call banner comes back through .active,
            // which autostarts while the alert is still up. The buttons and
            // the words say whichever is true when they are read. SwiftUI
            // keeps the failure that the alert came up with, so a newer one
            // is read from the controller.
            switch controller.isRunning ? nil : (controller.pendingFailure ?? presented).remedy {
            case .tryAgain:
                Button("Try Again") {
                    controller.dismissFailure()
                    beginOrConfirm()
                    LogFile.write("[screen] Try Again pressed on the Connection Failed alert")
                }
                // Marks the preferred button, as in the Use HTTPS? alert.
                .keyboardShortcut(.defaultAction)
                cancelFailure
            case .openSettings:
                Button("Open Settings") {
                    controller.dismissFailure()
                    openURL.appSettings()
                    LogFile.write("[screen] Open Settings pressed on the Connection Failed alert")
                }
                .keyboardShortcut(.defaultAction)
                cancelFailure
            case .changeField, nil:
                Button("OK") {
                    controller.dismissFailure()
                    LogFile.write("[screen] OK pressed")
                }
            }
        } message: { presented in
            let failure = controller.pendingFailure ?? presented
            Text(failure.explanation + (controller.isRunning
                ? " Ammy is trying again."
                : failure.remedy == .changeField ? " Tap Start to try again." : ""))
        }
    }

    private var cancelFailure: some View {
        Button("Cancel", role: .cancel) {
            controller.dismissFailure()
            LogFile.write("[screen] Cancel pressed on the Connection Failed alert")
        }
    }

    /// The form, which scrolls to the line under the Address field when that
    /// comes up. With the keyboard up, it comes up behind the buttons. It also
    /// scrolls to the field being edited when the buttons get taller, as they
    /// do at the accessibility text sizes once Restart is over Stop. iOS
    /// scrolls to the field only when the keyboard comes up. Ammy doesn't
    /// scroll then, because that could stop iOS's scroll and leave the field
    /// behind the keyboard (HISTORY.md, Dec 31, 2026).
    private var page: some View {
        ScrollViewReader { list in
            form
                .onChange(of: controller.addressProblem) { _, problem in
                    if problem != nil { withAnimation { list.scrollTo(Self.addressLine) } }
                }
                .onChange(of: buttonsHeight) { old, new in
                    guard new > old, barOnKeyboard, let editedField else { return }
                    LogFile.write("[bar] the buttons grew to \(new) pt, so the list scrolls to the field being edited")
                    // After the page has its new room.
                    Task { withAnimation { list.scrollTo(editedField) } }
                }
        }
    }

    private static let addressLine = "address line"

    /// What you set up once.
    ///
    /// No title over the page, and one over each of the first two sections,
    /// since Dec 30, 2026, as the owner asked: "remove the title. add section
    /// titles "now playing" and "endpoint."" Apple's Toolbars page says not to
    /// title a window with the app's name, and that the title area can stay
    /// empty. History and Version name themselves. No footer, since Dec 16,
    /// 2026, when the owner had the one under Address and Key taken out.
    private var form: some View {
        Form {
            if !controller.monitor.authorized {
                MediaAccessPrompt(monitor: controller.monitor)
            }

            if let failure = controller.failedStart {
                Section {
                    NoticeText(title: PushOutcome.failureTitle, detail: failure.explanation)
                        .accessibilityElement(children: .combine)
                        .copyMenu("\(PushOutcome.failureTitle)\n\(failure.explanation)", for: "the Connection Failed row")
                    Button("Try Again") {
                        beginOrConfirm()
                        LogFile.write("[screen] Try Again pressed")
                    }
                }
            }

            Section("Now Playing") {
                NowPlayingRow(monitor: controller.monitor)
            }

            // The relay's /now-playing path stays out of the placeholder,
            // because that path is one receiver's convention, not a rule of
            // the app.
            //
            // Labels persist where placeholders vanish, so the rows' names
            // are above their fields and each placeholder shows only
            // whether its field must be filled in.
            // Label above a full-width field, rather than Mail's two-column
            // row. Both values here are long enough to overflow a shared
            // row, and LabeledContent's response to that is to stack them
            // anyway, so the layout would silently change shape depending
            // on how long someone's address happened to be. Doing it on
            // purpose keeps it fixed, and gives the value the whole width.
            //
            // Both rows get the same treatment even though "Optional" would
            // fit on one line. Matching rows read as one thing, and the key
            // is as long as the address in practice.
            //
            // The visible label is hidden from VoiceOver and applied to the
            // field instead, so it is announced once as a labeled control
            // rather than twice as loose text.
            Section("Endpoint") {
                // The connection's state leads the address it's about, since
                // Dec 17, 2026, as the owner asked: "move 'endpoint' card to
                // the top of the second section and rename it to 'status'".
                // Issun's pairing cards start with a Status card the same way.
                //
                // While Ammy waits for a push to come back, a spinner is
                // beside the word, at the end of the row, as in Nuzzle's
                // status. Until Dec 26, 2026, the spinner was there alone, so
                // a first connection and a reconnection looked the same.
                LabeledContent("Status") {
                    HStack {
                        Text(controller.linkStatus)
                            // At the largest text size "Reconnecting" and its
                            // spinner need more room than an iPhone SE has, and
                            // iOS broke the word in two. So it gets smaller there.
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        if controller.resolving {
                            ProgressView()
                                // The word says the same.
                                .accessibilityHidden(true)
                        }
                    }
                }
                .animation(.default, value: controller.resolving)
                // VoiceOver reads the row in one piece.
                .accessibilityElement(children: .combine)
                VStack(alignment: .leading, spacing: .rowLineGap) {
                    Text("Address")
                        .accessibilityHidden(true)
                    TextField("Required", text: $controller.endpoint)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .textContentType(.URL)
                        .submitLabel(.next)
                        .focused($editedField, equals: .url)
                        .onSubmit {
                            editedField = .key
                            LogFile.write("[screen] Next pressed on the keyboard")
                        }
                        .accessibilityLabel("Address")
                }
                .id(Field.url)
                // Until the address changes, and as Albums says that a link
                // can't be used.
                if let problem = controller.addressProblem {
                    Label(problem.explanation, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Color.secondary)
                        .id(Self.addressLine)
                }
                VStack(alignment: .leading, spacing: .rowLineGap) {
                    Text("Key")
                        .accessibilityHidden(true)
                    SecureField("Optional", text: $controller.key)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .focused($editedField, equals: .key)
                        .onSubmit { LogFile.write("[screen] Done pressed on the keyboard") }
                        .accessibilityLabel("Key")
                }
                .id(Field.key)
                // A row that acts, in the tint color, like Passwords' "Scan
                // QR Code" for a verification code. Fills in both fields from
                // a receiver's code (CodeScanner.swift); hidden on a device
                // whose camera VisionKit can't scan with.
                if CodeScannerSheet.isSupported {
                    Button("Scan QR Code") {
                        scanning = true
                        LogFile.write("[screen] Scan QR Code pressed")
                    }
                }
            }

            // A group of its own: it is a way out of this screen rather than
            // another fact about the current one.
            Section {
                NavigationLink("History") {
                    LinkHistoryView()
                        // Late, and only a fallback: should the page's
                        // transitions never arrive, the bar still moves out of the way.
                        .onAppear { barOnPage = true }
                        .onDisappear { barOnPage = false }
                }
            }

            // A section of its own at the very bottom, since Dec 17, 2026, as
            // the owner asked: "move 'version' to its own section at the very
            // bottom".
            Section {
                LabeledContent("Version", value: Bundle.main.displayVersion)
                    .copyMenu(Bundle.main.displayVersion, for: "the version")
            }
        }
        .sheet(isPresented: $scanning, onDismiss: { LogFile.write("[screen] Scanner closed") }) {
            CodeScannerSheet { code in
                // Only what the code contains; a missing half keeps its field.
                if let endpoint = code.endpoint { controller.endpoint = endpoint }
                if let key = code.key { controller.key = key }
            }
        }
        .alert("Use HTTPS?", isPresented: Binding(
            get: { schemeToConfirm != nil },
            set: { if !$0 { schemeToConfirm = nil } }
        ), presenting: schemeToConfirm) { resolved in
            Button("Use HTTPS") {
                controller.endpoint = resolved
                schemeToConfirm = nil
                Task { await start() }
                LogFile.write("[screen] Use HTTPS pressed")
            }
            // Not dead code on a device with no keyboard. This is what marks
            // the preferred action, and on iOS 26 the preferred action in an
            // alert renders as a filled button rather than plain blue text.
            // Without it the system emphasises the .cancel button instead,
            // which is backwards here. Declining the suggestion would be the
            // one that looks like the thing to press.
            //
            // ButtonRole.confirm does NOT do this. It exists in iOS 26 but
            // does not produce the filled treatment.
            .keyboardShortcut(.defaultAction)
            // Cancel, the name Apple gives the button that leaves an alert
            // without acting (HIG, Alerts). The typed address stays in its
            // field either way.
            //
            // The .cancel *role* stays regardless of the label. It sets the
            // button's placement and weight, answers the Escape key on a
            // hardware keyboard, and marks this as the dismissive action for
            // accessibility. (It does not add a swipe or tap-outside gesture, because
            // alerts are strictly modal. That is sheets.)
            Button("Cancel", role: .cancel) {
                schemeToConfirm = nil
                LogFile.write("[screen] Cancel pressed on the Use HTTPS? alert")
            }
        } message: { resolved in
            // HTTPS and HTTP are capitalised as prose; the scheme inside
            // the address stays lowercase, because that is part of the address
            // rather than a word in a sentence.
            Text("iOS blocks plain HTTP, so Ammy will send to \(resolved).")
        }
    }

    /// Start/Stop, floating at the foot of the screen.
    private var bar: some View {
        // Three states, two slots.
        //
        //   idle              [ Start ]                 prominent
        //   running           [ Stop ]                  glass
        //   running + edited  [ Stop ][ Restart ]       glass + prominent
        //
        // IDs are assigned by ROLE, not by button, and that is the whole
        // trick. glassEffectID is a separate identity from SwiftUI's
        // own, so the material follows the slot even when the view
        // inside it is torn down and rebuilt, which is exactly the
        // limitation that made a plain style swap read as a hard cut.
        //
        // "primary" is Start and Restart. Pressing Stop while split
        // therefore grows Restart out to full width and relabels it,
        // rather than replacing it. "secondary" is Stop alone, so it
        // merges into the primary as that expands past it.
        //
        // The one transition this cannot also smooth is Start to Stop,
        // since those are different roles occupying the same space. They
        // cross-fade in place, which is acceptable because the label is
        // changing anyway. Trying to give Start the same ID as Stop
        // would fix that one and break the split, which matters more.
        // GUESS: 8. The container's spacing is the *blend threshold*,
        // how close two glass surfaces must be before they merge into
        // one another. That governs behavior mid-transition, so it
        // cannot be measured from a screenshot. Matched to the layout
        // gap below because the published examples set the two equal;
        // that is convention, not evidence. Tune by watching the split.
        GlassEffectContainer(spacing: 8) {
            // Measured: Apple leaves 8pt between the Music/News tab bar
            // and its detached search button. Glass ends at x=566, next
            // glass begins at x=584 in a 2x screenshot.
            arranged {
                Button(action: stopSession) {
                    // Medium, as an alert's Cancel is. Start and Restart
                    // are Semibold, as an alert's preferred button and
                    // iOS's own wide Continue are. Measured from the ink
                    // of iOS 27.2's pictures in the look audit of Dec 16,
                    // 2026 (design library, audits/ammy-2026-12-16, A1).
                    Text("Stop")
                        .fontWeight(.medium)
                }
                .buttonStyle(.glass)
                .glassEffectID("secondary", in: glass)
                .controlSize(.large)
                .buttonSizing(.flexible)
            } primary: {
                Button(action: primaryAction) {
                    Text(primaryTitle)
                        .fontWeight(.semibold)
                        // The glass morphs; the word does not. Label
                        // changes never interpolate, so this fades
                        // the text while the pill morphs underneath.
                        .contentTransition(.opacity)
                        .prominentWords()
                }
                .buttonStyle(.glassProminent)
                .glassEffectID("primary", in: glass)
                .controlSize(.large)
                .buttonSizing(.flexible)
                .disabled(!canAutoStart)
            }
        }
        // VoiceOver reads a copy of the buttons behind the bar instead of the
        // glass buttons. Inside the GlassEffectContainer, the accessibility
        // tree kept Stop at the width it has alone once Restart appeared
        // beside it, so VoiceOver's focus on Stop took in both buttons. The
        // copy's frames are the drawn buttons' in every state, measured in
        // iOS 27.2 simulators on Dec 23, 2026 (HISTORY.md, that date), and
        // the glass and its morph stay as they are. The copy draws nothing
        // and takes no touches.
        .accessibilityHidden(true)
        .background {
            accessibleButtons
                .buttonStyle(.plain)
                .allowsHitTesting(false)
        }
        .background(alignment: .top) { BlurStart() }
        // Centered where they don't span the gaps below.
        .frame(maxWidth: widest)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { buttonsHeight = $0 }
        // .animation(value:) rather than withAnimation, because one of
        // the triggers is a TextField binding writing straight to the
        // controller, so there is no call site here to wrap.
        // 0.4s measured off Music's tab bar collapsing into its search
        // field, 24 frames at 60fps. That transition is far larger than
        // this one (five elements to two, with the widths changing
        // completely), so treat it as an upper bound rather than a
        // target; if this reads slow, shorten it.
        // Duration measured. The bounce is SwiftUI's snappy spring, 0.15 in
        // SwiftUI's interface, the value guessed here before Dec 7, 2026.
        .animation(.snappy(duration: 0.4), value: controller.isRunning)
        .animation(.snappy(duration: 0.4), value: isEdited)
        // The gap above the buttons is SwiftUI's own padding, or
        // `keyboardTopGap` with the keyboard up. There's none on an iPhone's
        // side, as in Nuzzle. iOS 26 doesn't give the page a touch from the
        // bar's top down, and an SE has little room there. The gap below them
        // targets `edgeGap` from the true screen edge on every device.
        // This subtracts whatever `bottomSafeArea` already provides, so
        // the two `bottomSafeArea` terms cancel and the total is pinned
        // at `edgeGap` whatever it reads.
        //
        // With the keyboard up the bar is on the keyboard's top edge, which
        // has no reserved zone beneath it, so the gap is `keyboardGap` from
        // that edge on every phone, and the buttons take their wider span,
        // `keyboardSideGap` from each side. One button or two, the rules are
        // the same.
        .padding(.top, onItsSide ? 0 : barOnKeyboard ? Self.keyboardTopGap : nil)
        .padding(.bottom, barOnKeyboard ? Self.keyboardGap : Self.edgeGap - bottomSafeArea)
        .padding(.horizontal, barOnKeyboard ? Self.keyboardSideGap : Self.sideGap)
    }

    /// The bar's buttons for VoiceOver, each filling its half, with the glass
    /// buttons' labels and actions. A `Text` here, even in a clear color, would
    /// move the blur behind the bar down, because iOS places it by the text in
    /// the bar (`BlurStart`).
    private var accessibleButtons: some View {
        arranged {
            Button(action: stopSession) { Color.clear }
                .accessibilityLabel("Stop")
        } primary: {
            Button(action: primaryAction) { Color.clear }
                .accessibilityLabel(Text(primaryTitle))
                .disabled(!canAutoStart)
        }
    }

    /// Start, or Restart while edited.
    private func primaryAction() {
        if controller.isRunning {
            // Restart: drop the old session first so the new endpoint is
            // what actually gets used.
            Task {
                await controller.stop()
                beginOrConfirm()
            }
            LogFile.write("[screen] Restart pressed")
        } else {
            beginOrConfirm()
            LogFile.write("[screen] Start pressed")
        }
    }

    @MainActor
    private func start() async {
        controller.stoppedByUser = false
        await controller.start()
    }

    /// The scheme check, then start. Shared by Start and Restart so a bare host
    /// typed during a restart gets the same confirmation it would on first run.
    @MainActor
    private func beginOrConfirm() {
        if PresenceRelay.needsScheme(controller.endpoint),
           let resolved = PresenceRelay.normalised(controller.endpoint) {
            schemeToConfirm = resolved.absoluteString
        } else {
            Task { await start() }
        }
    }

    @MainActor
    private func stopSession() {
        Task {
            await controller.stop()
            controller.stoppedByUser = true   // coming back to the app must not restart it
        }
        LogFile.write("[screen] Stop pressed")
    }

    /// What Ammy does each time it comes to the front, its launch included.
    @MainActor
    private func cameToFront() async {
        controller.appDidBecomeActive()
        // The monitor reads the device, not the relay, so it runs whether or
        // not a session does. That is what lets Now Playing and the access
        // prompt say something true before anything has started. Coming back
        // from Settings with access newly granted, it asks again. Once access
        // is granted, this costs nothing.
        await controller.monitor.start()
        await autoStartIfPossible()
        // Only now, because Ammy doesn't start by itself while the fields
        // differ from what the last Start saved.
        if let typedEndpoint, typedEndpoint != controller.endpoint {
            controller.endpoint = typedEndpoint
            LogFile.write("[app] put back the address that was in the URL field before iOS ended Ammy")
        }
    }

    /// Ammy begins reporting whenever it comes to the front without a session
    /// running, whether launched cold, or brought back after one ended in
    /// failure, by any means: the icon, the app switcher, or a Shortcuts
    /// `Open App` action. The one exception is a session the person stopped
    /// themselves. The only other start that no button made is the Start
    /// Sending action's (StartSendingIntent.swift), in the background.
    ///
    /// A session that failed leaves the process alive but idle. iOS suspends
    /// it rather than killing it, so while only a cold launch autostarted,
    /// opening Ammy after (say) the PC slept for half an hour silently did
    /// nothing.
    ///
    /// Deliberately does not prompt. Something launching Ammy unattended must
    /// not meet a modal it cannot answer, and by the time autostart matters the
    /// stored address has already been resolved by an interactive start.
    ///
    /// It sends only what the last Start saved. The Address and Key fields hold
    /// whatever is typed so far, and a trip through Control Center or another
    /// app while someone typed used to start a session with half an address.
    /// With the Use HTTPS? alert up, it started one before the alert was
    /// answered.
    ///
    /// A cold launch calls it twice, from `.task` and from the change to
    /// active, and `isRunning` is set only after `start()` has waited twice.
    /// The second call joins the first one's start. `starting` keeps it from
    /// writing that it starts a session too, a line that went to log sharing
    /// for a start that didn't happen.
    @MainActor
    private func autoStartIfPossible() async {
        guard !controller.stoppedByUser, !controller.isRunning, canAutoStart,
              !controller.configChanged else { return }
        if !controller.starting {
            LogFile.write("[app] starting a session by itself, with what the last Start saved")
        }
        await controller.start(byItself: true)
    }
}

/// Hears UIKit say that the page it is in has begun to disappear, as its
/// slide away starts, and that it has appeared, once its slide back has
/// settled; a swipe back that's called off never gets that far. SwiftUI's
/// onAppear and onDisappear for the page above come later.
private struct PageTransitions: UIViewControllerRepresentable {
    var willDisappear: @MainActor () -> Void
    var didAppear: @MainActor () -> Void

    func makeUIViewController(context: Context) -> Listener { Listener() }

    func updateUIViewController(_ listener: Listener, context: Context) {
        listener.willDisappear = willDisappear
        listener.didAppear = didAppear
    }

    final class Listener: UIViewController {
        var willDisappear: (@MainActor () -> Void)?
        var didAppear: (@MainActor () -> Void)?

        override func loadView() {
            view = UIView()
            view.isUserInteractionEnabled = false
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            willDisappear?()
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            didAppear?()
        }
    }
}

/// Gives the page it is in the bar's room as UIKit safe area, on the view
/// controller the navigation controller holds for the page. iOS rests Picture
/// in Picture 10 pt above the bottom safe area an app's page reports to
/// SpringBoard, and room that SwiftUI reserves by itself (safeAreaBar,
/// safeAreaInset, safeAreaPadding) never reaches UIKit, so PiP covered the
/// bar. Only the main page gets it, because History has no bar.
private struct BarRoom: UIViewControllerRepresentable {
    var height: CGFloat

    func makeUIViewController(context: Context) -> Setter { Setter() }

    func updateUIViewController(_ setter: Setter, context: Context) {
        setter.height = height
    }

    final class Setter: UIViewController {
        var height: CGFloat = 0 {
            didSet { if height != oldValue { apply() } }
        }

        override func loadView() {
            view = UIView()
            view.isUserInteractionEnabled = false
        }

        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            if parent != nil { apply() }
        }

        override func viewIsAppearing(_ animated: Bool) {
            super.viewIsAppearing(animated)
            apply()
        }

        /// The view controller the navigation controller holds, with this one
        /// somewhere inside it.
        private var page: UIViewController? {
            var candidate = parent
            while let controller = candidate {
                if controller.parent is UINavigationController { return controller }
                candidate = controller.parent
            }
            return nil
        }

        private func apply() {
            guard let page else {
                let chain = sequence(first: self as UIViewController, next: \.parent)
                    .map { String(String(describing: type(of: $0)).prefix(40)) }
                    .joined(separator: " in ")
                LogFile.write("[bar] bar room \(height) pt, with no page to give it to yet, \(chain, privacy: .public)")
                return
            }
            let old = page.additionalSafeAreaInsets.bottom
            guard old != height else { return }
            page.additionalSafeAreaInsets.bottom = height
            LogFile.write("[bar] bar room changed from \(old) to \(height) pt, page \(String(String(describing: type(of: page)).prefix(40)), privacy: .public)")
        }
    }
}
