import Foundation
import MediaPlayer
import UIKit

struct Track: Equatable {
    var title: String
    var artist: String
    var album: String
    var duration: TimeInterval
    var elapsed: TimeInterval

    /// Apple Music catalog ID. The relay uses this for an exact artwork lookup
    /// with no fuzzy matching. Local files report "0".
    var storeID: String

    /// The cover, already JPEG-encoded: iOS's own artwork when it provides
    /// one, otherwise the catalog's, fetched by store ID (see
    /// NowPlayingMonitor.fetchFromCatalog), and nil while neither has one. It
    /// goes to the receiver too, so a receiver doesn't depend on the iTunes
    /// search index, which misses many smaller and independent releases.
    var artworkJPEG: Data?

    /// Playing from a live station, where there is no position to report.
    var live: Bool = false

    /// Marked explicit, the "E" Music shows beside the title. MediaPlayer's
    /// answer is a plain Bool, so false covers both a clean track and one it
    /// has no rating for, which is why PresenceRelay sends only a true.
    var explicit: Bool = false

    /// Identity for change detection, so elapsed is excluded on purpose.
    var key: String { "\(title)|\(artist)|\(album)" }

    /// Which edition of the song this is: the key, and whether it's marked
    /// explicit. A song's clean and explicit editions share a title, artist
    /// and album, so the key alone would take a move from one to the other
    /// for no change. A new edition is pushed at once (PresenceController),
    /// and the Now Playing row slides to it. The key stays what the cover is
    /// cached by.
    var edition: String { "\(key)|\(explicit)" }
}

@MainActor
final class NowPlayingMonitor: ObservableObject {
    @Published private(set) var track: Track?
    @Published private(set) var isPlaying = false
    /// Starts as whatever iOS already has on record, read synchronously, so a
    /// launch with access granted never draws a frame that says otherwise.
    /// Starting at false made the access prompt at the top of the screen
    /// appear and vanish on every launch.
    @Published private(set) var authorized = MPMediaLibrary.authorizationStatus() == .authorized

    /// Where Media & Apple Music access stands, which decides what the access
    /// prompt at the top of the screen offers: the system's own question while
    /// it hasn't been asked, Settings once it has been refused, and nothing it
    /// can offer when Screen Time restricts it.
    @Published private(set) var access = MPMediaLibrary.authorizationStatus()

    /// The current track's cover as an image, for the Now Playing row. It is the
    /// same picture that was JPEG-encoded for the push, kept rather than
    /// decoded back out of the JPEG on every 5s refresh. Nil with no track or
    /// no cover.
    @Published private(set) var artworkImage: UIImage?

    /// Whether the latest change of song went to the song before it in
    /// Music's queue, as Previous does. The Now Playing row slides the other
    /// way then, as Music's mini player does.
    @Published private(set) var steppedBack = false

    /// Where the song playing is in Music's queue, from MediaPlayer, or nil
    /// where it has no answer.
    private var queueIndex: Int?

    private let player = MPMusicPlayerController.systemMusicPlayer
    private var pollTimer: Timer?
    private var running = false

    // refresh() runs on every playback notification and every 5s poll.
    // Re-encoding a JPEG that often is pure waste, so keep the last one.
    private var artworkKey: String?
    private var artworkData: Data?
    private var artworkSource: UIImage?

    /// A start that is waiting on the permission answer, which a second caller
    /// joins rather than skips.
    private var starting: Task<Void, Never>?

    /// The catalog's song, shown in place of Music's while Ammy runs with
    /// `-demoStoreID` (DemoSong.swift).
    private var demo: (track: Track, image: UIImage?)?

    /// Idempotent. The view starts the monitor when it appears and again on
    /// coming to the front, the access prompt starts it, and
    /// PresenceController.start() asks again for every session, including
    /// every Restart. Without the guard each of those added another pair of
    /// notification observers and another 5s timer on top of the last.
    ///
    /// A caller that arrives while another is still waiting for the permission
    /// answer waits for that same answer. It used to return at once, with
    /// `authorized` not yet set, and PresenceController took that as no access
    /// and quietly dropped the session it was starting.
    func start() async {
        if let starting {
            await starting.value
            return
        }
        guard !running else { return }
        let begin = Task { await self.begin() }
        starting = begin
        await begin.value
        starting = nil
    }

    private func begin() async {
        running = true

        // The first time Ammy opens, iOS's question about access comes after
        // the App Analytics page's.
        if MPMediaLibrary.authorizationStatus() == .notDetermined {
            await LogSharing.answered()
        }
        let asked = Date()
        let status: MPMediaLibraryAuthorizationStatus = await withCheckedContinuation { cont in
            MPMediaLibrary.requestAuthorization { cont.resume(returning: $0) }
        }
        LogFile.write("[music] media access \(Self.describe(status), privacy: .public), answered in \(asked.millisecondsAgo) ms")
        access = status
        authorized = (status == .authorized)
        guard authorized else { running = false; return }

        if let id = DemoSong.storeID {
            Task { await showDemo(id) }
        }

        pollTimer?.invalidate()
        player.beginGeneratingPlaybackNotifications()
        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(refresh),
                       name: .MPMusicPlayerControllerNowPlayingItemDidChange, object: player)
        nc.addObserver(self, selector: #selector(refresh),
                       name: .MPMusicPlayerControllerPlaybackStateDidChange, object: player)

        // Notifications are flaky for cloud/catalog tracks that aren't in the
        // local library, so poll as a fallback. 5s is a reasonable tradeoff.
        pollTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        refresh()
    }

    @objc func refresh() {
        if let demo {
            isPlaying = true
            track = demo.track
            artworkImage = demo.image
            return
        }

        isPlaying = (player.playbackState == .playing)

        guard let item = player.nowPlayingItem else {
            track = nil
            artworkImage = nil
            queueIndex = nil
            log("nothing playing")
            return
        }

        let title = item.title ?? "Unknown Track"
        let artist = item.artist ?? item.albumArtist ?? "Unknown Artist"
        let album = item.albumTitle ?? ""

        // A live station such as Apple Music 1 reports the song it is playing,
        // with that song's real length, but no position, so currentPlaybackTime is
        // NaN (seen 23 Sept 2026 on Apple Music 1, "the cure", length 297 s).
        // Sent as a length with the position stuck at 0, every push says "0
        // seconds in", and the receiver's progress bar snaps back to the start
        // on each heartbeat. So a station reports no length at all, which every
        // receiver already reads as "no progress bar", and says it is live.
        let position = player.currentPlaybackTime
        let live = !position.isFinite

        let jpeg = artwork(for: item, key: "\(title)|\(artist)|\(album)")
        artworkImage = jpeg == nil ? nil : artworkSource

        let next = Track(
            title: title,
            artist: artist,
            album: album,
            duration: live ? 0 : Self.seconds(item.playbackDuration),
            elapsed: Self.seconds(position),
            storeID: item.playbackStoreID,
            artworkJPEG: jpeg,
            live: live,
            explicit: item.isExplicitItem
        )

        // Previous moves back one place in the queue. Everything else counts
        // as going forward: a skip, the end of a song, a new queue, and any
        // change MediaPlayer gives no place for.
        let reported = player.indexOfNowPlayingItem
        let index = reported == NSNotFound ? nil : reported
        if next.edition != track?.edition {
            if let index, let queueIndex {
                steppedBack = index == queueIndex - 1
            } else {
                steppedBack = false
            }
        }
        queueIndex = index
        track = next

        // The song's title, artist, album and catalog ID are private.
        let albumName: LogMessage = album.isEmpty ? "none" : "\(album)"
        let place: LogMessage = index.map { place -> LogMessage in "queue index \(place)" } ?? "no queue index"
        log("\(isPlaying ? "playing" : "paused", privacy: .public) \(title) by \(artist), album \(albumName), "
            + "store ID \(next.storeID)\(live ? ", live" : "", privacy: .public)\(next.explicit ? ", explicit" : "", privacy: .public), \(place)")
    }

    /// What the log file was last told about the music, so a line goes in
    /// when that changes and not on every 5 s poll.
    private var logged: LogMessage?

    private func log(_ summary: LogMessage) {
        guard summary != logged else { return }
        logged = summary
        LogFile.write("[music] \(summary)")
    }

    private static func describe(_ status: MPMediaLibraryAuthorizationStatus) -> String {
        switch status {
        case .authorized: return "allowed"
        case .denied: return "denied"
        case .restricted: return "restricted"
        case .notDetermined: return "not asked"
        @unknown default: return "unknown, raw value \(status.rawValue)"
        }
    }

    /// Cover art for the current item, encoded once per track.
    ///
    /// Artwork for a cloud track can be nil on the first read and populated a
    /// moment later, so a nil result is cached as "not yet" rather than "none".
    /// The next poll tries again.
    private func artwork(for item: MPMediaItem, key: String) -> Data? {
        if artworkKey == key, let cached = artworkData { return cached }

        // iOS's own copy first: the size wanted, then whatever size the
        // artwork says it has, in case nothing it contains is as large as 512.
        if let art = item.artwork,
           let image = art.image(at: CGSize(width: 512, height: 512)) ?? art.image(at: art.bounds.size),
           let jpeg = image.jpegData(compressionQuality: 0.8) {
            remember(key: key, jpeg: jpeg, image: image)
            LogFile.write("[artwork] cover from iOS, \(jpeg.count / 1024) KB")
            return jpeg
        }

        fetchFromCatalog(storeID: item.playbackStoreID, key: key)
        return nil
    }

    private func remember(key: String, jpeg: Data, image: UIImage) {
        artworkKey = key
        artworkData = jpeg
        artworkSource = image
    }

    // MARK: - The catalog, when iOS has no cover

    /// The track whose cover is being fetched from the catalog.
    private var catalogFetching: String?
    /// The last track the catalog couldn't cover. A final answer (not in the
    /// catalog, or no cover there) isn't asked again for that track; a failed
    /// request is, after `catalogRetry`.
    private var catalogFailed: (key: String, at: Date, final: Bool)?
    private static let catalogRetry: TimeInterval = 60

    /// Asks Apple's public catalog for the cover, by the song's store ID.
    ///
    /// iOS sometimes has no cover to give for a song streamed from Apple
    /// Music. The artwork object exists, but `image(at:)` returns nil,
    /// "especially when loading an artwork for the first time" (Apple
    /// Developer Forums thread 743898, several developers, no Apple reply or
    /// fix). Seen on 24 Sept 2026: "Handle (feat. Don Toliver)" showed an
    /// empty square in Ammy while the Lock Screen, which gets its cover
    /// another way, showed it, and other songs from the same album were fine.
    ///
    /// iTunes Lookup by store ID, as Issun asks it for Discord's
    /// cover. It is an exact lookup, never a search by name, so it can't pick the
    /// wrong cover. No entitlement is needed. Local files have no store ID and
    /// nothing to look up.
    private func fetchFromCatalog(storeID: String, key: String) {
        let id = storeID.trimmingCharacters(in: .whitespaces)
        guard !id.isEmpty, id != "0", id != "-1", catalogFetching != key else { return }
        if let failed = catalogFailed, failed.key == key,
           failed.final || Date().timeIntervalSince(failed.at) < Self.catalogRetry {
            return
        }

        catalogFetching = key
        LogFile.write("[artwork] iOS has no cover for store ID \(id), so Ammy is asking the catalog")
        let asked = Date()
        Task {
            let result = await Self.catalogCover(storeID: id)
            if catalogFetching == key { catalogFetching = nil }
            // A skip while this was in flight: the answer belongs to the song
            // before, so it is dropped, and it leaves the current song's
            // bookkeeping alone.
            let current = track?.key == key
            let dropped = current ? "" : ", dropped because the song changed"
            switch result {
            case .success(let cover):
                LogFile.write("[artwork] cover from the catalog for store ID \(id), \(cover.jpeg.count / 1024) KB in \(asked.millisecondsAgo) ms\(dropped, privacy: .public)")
                guard current else { return }
                catalogFailed = nil
                remember(key: key, jpeg: cover.jpeg, image: cover.image)
                refresh()
            case .failure(let failure):
                let final = failure.final ? ", final for this song" : ""
                LogFile.write("[artwork] no cover from the catalog for store ID \(id) after \(asked.millisecondsAgo) ms, "
                    + "\(failure.detail)\(final, privacy: .public)\(dropped, privacy: .public)")
                guard current else { return }
                catalogFailed = (key, Date(), failure.final)
            }
        }
    }

    private struct CatalogFailure: Error {
        /// What went wrong, with an error's message private in log sharing.
        let detail: LogMessage
        /// The catalog answered and the answer was no, so asking again for the
        /// same song won't change it.
        let final: Bool
    }

    private static func catalogCover(storeID: String) async -> Result<(jpeg: Data, image: UIImage), CatalogFailure> {
        // The device's region first, since an ID from one country's catalog
        // may not resolve in the lookup's default, the US. Then without a
        // country, the form Issun uses. The region is only a
        // stand-in for the Apple Music storefront, and the API refuses some
        // region codes outright (400 for "zz", checked 24 Sept 2026).
        var countries: [String?] = [nil]
        if let region = Locale.current.region?.identifier.lowercased() {
            countries.insert(region, at: 0)
        }
        // A failure worth asking again outranks a final answer from the other
        // country, because the country that failed may be the only one with
        // the song. Albums' lookup does the same.
        var retryable: CatalogFailure?
        var last = CatalogFailure(detail: "no lookup was made", final: false)
        for country in countries {
            switch await coverURL(storeID: storeID, country: country) {
            case .success(let url):
                return await download(url)
            case .failure(let why):
                last = why
                if !why.final { retryable = why }
            }
        }
        return .failure(retryable ?? last)
    }

    private static func coverURL(storeID: String, country: String?) async -> Result<URL, CatalogFailure> {
        var lookup = URLComponents(string: "https://itunes.apple.com/lookup")!
        lookup.queryItems = [
            URLQueryItem(name: "id", value: storeID),
            URLQueryItem(name: "entity", value: "song"),
        ]
        if let country {
            lookup.queryItems?.append(URLQueryItem(name: "country", value: country))
        }
        guard let url = lookup.url else {
            return .failure(.init(detail: "couldn't build the lookup URL", final: true))
        }
        do {
            let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 10))
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard status == 200 else {
                // Only a 400 is final. It is the API refusing the request's
                // parameters, such as a region code it doesn't know. Albums'
                // and Issun's lookups ask again after any other status, and
                // so does this one, after the 429 the lookup answers past its
                // rate limit as much as after a 503.
                return .failure(.init(detail: "lookup answered \(status)", final: status == 400))
            }
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let first = (json["results"] as? [[String: Any]])?.first
            else { return .failure(.init(detail: "not in the catalog", final: true)) }
            guard let small = first["artworkUrl100"] as? String, !small.isEmpty,
                  let smallURL = URL(string: small)
            else { return .failure(.init(detail: "in the catalog, with no cover", final: true)) }
            return .success(sized(smallURL, pixels: 512))
        } catch {
            return .failure(.init(detail: "\(error)", final: false))
        }
    }

    /// The cover at `pixels` square. Apple's image server draws a cover at any
    /// size when the last part of its path asks for it, so .../100x100bb.jpg
    /// becomes .../512x512bb.jpg. Issun relies on the same, and Albums'
    /// `Album.artworkURL(pixelSize:)` is the same function. Any other address
    /// is used as it is.
    private static func sized(_ url: URL, pixels: Int) -> URL {
        guard url.host()?.hasSuffix("mzstatic.com") == true, url.path().contains("/image/thumb/") else {
            return url
        }
        let resized = url.deletingLastPathComponent().appending(path: "\(pixels)x\(pixels)bb.jpg")
        var components = URLComponents(url: resized, resolvingAgainstBaseURL: false)
        components?.query = nil
        return components?.url ?? resized
    }

    private static func download(_ url: URL) async -> Result<(jpeg: Data, image: UIImage), CatalogFailure> {
        do {
            let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 10))
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard status == 200 else {
                return .failure(.init(detail: "the cover answered \(status)", final: (400..<500).contains(status)))
            }
            guard let image = UIImage(data: data), let jpeg = image.jpegData(compressionQuality: 0.8) else {
                return .failure(.init(detail: "the cover wasn't an image", final: true))
            }
            return .success((jpeg, image))
        } catch {
            return .failure(.init(detail: "\(error)", final: false))
        }
    }

    // MARK: - The demo song

    /// Shows the catalog's song in place of Music's, for pictures taken in the
    /// simulator, which has no Music app. The cover comes from catalogCover,
    /// as a streamed song's does when iOS has none, and the row shows the song
    /// once both have arrived.
    private func showDemo(_ id: String) async {
        guard var song = await DemoSong.track(id) else { return }
        var image: UIImage?
        switch await Self.catalogCover(storeID: id) {
        case .success(let cover):
            song.artworkJPEG = cover.jpeg
            image = cover.image
            LogFile.write("[demo] cover from the catalog for store ID \(id), \(cover.jpeg.count / 1024) KB")
        case .failure(let failure):
            LogFile.write("[demo] no cover from the catalog for store ID \(id), \(failure.detail)")
        }
        demo = (song, image)
        refresh()
    }

    /// Live read, not the snapshot stored on `track`. Immediately after a
    /// track change this can still report the previous song's position, which
    /// is why PresenceController re-sends a correction a few seconds later.
    var liveElapsed: TimeInterval {
        Self.seconds(player.currentPlaybackTime)
    }

    /// A time from MediaPlayer that is safe to keep. Non-finite becomes 0.
    ///
    /// A live station such as Apple Music 1 has no length and no fixed
    /// position, and MediaPlayer reports both as NaN. Passed through, that
    /// crashed the app. JSONSerialization can't write NaN and raises an
    /// Objective-C exception rather than throwing, so the `try?` around it in
    /// PresenceRelay can't catch the exception. NaN also never equals itself, so a
    /// station's Track would never have compared equal to its own last reading.
    /// 0 is what every receiver already reads as "no progress bar".
    private static func seconds(_ value: TimeInterval) -> TimeInterval {
        value.isFinite ? value : 0
    }

    deinit {
        player.endGeneratingPlaybackNotifications()
    }
}
