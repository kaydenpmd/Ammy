import Foundation

/// Ammy started with `-demoStoreID <catalog ID>` shows that song in the Now
/// Playing row as if Music were playing it, for pictures taken in the
/// simulator, which has no Music app (listing-pictures.yml). The song's title,
/// artist and album come from Apple's catalog when Ammy starts, and
/// NowPlayingMonitor.showDemo gets its cover the way it gets a streamed song's
/// when iOS has none, so nothing of the song is in the repository. Nobody
/// passes the argument on a phone, and without it nothing here runs.
///
/// From the look audit's lab of Dec 16, 2026, on the look-audit branch, where
/// it is LabSong.
enum DemoSong {
    /// The catalog ID passed with `-demoStoreID`, or nil without one.
    static var storeID: String? {
        let id = UserDefaults.standard.string(forKey: "demoStoreID") ?? ""
        return id.isEmpty ? nil : id
    }

    /// The song as Music would describe it, from iTunes Lookup, with no cover.
    /// It writes a line either way.
    static func track(_ id: String) async -> Track? {
        guard let lookup = URL(string: "https://itunes.apple.com/lookup?id=\(id)&country=us") else { return nil }
        do {
            let (data, _) = try await URLSession.shared.data(from: lookup)
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let song = (json["results"] as? [[String: Any]])?.first,
                  let title = song["trackName"] as? String,
                  let artist = song["artistName"] as? String
            else {
                LogFile.write("[demo] the catalog has no song \(id)")
                return nil
            }
            LogFile.write("[demo] showing \(title) by \(artist), store ID \(id)")
            return Track(
                title: title,
                artist: artist,
                album: song["collectionName"] as? String ?? "",
                duration: (song["trackTimeMillis"] as? Double ?? 0) / 1000,
                elapsed: 0,
                storeID: id,
                artworkJPEG: nil,
                explicit: (song["trackExplicitness"] as? String) == "explicit"
            )
        } catch {
            LogFile.write("[demo] the catalog lookup for \(id) failed: \(error)")
            return nil
        }
    }
}
