import Foundation
import UIKit

/// LAB (look-audit, Dec 16, 2026): never merged.
///
/// The look audit's UI test launches Ammy with `-labStoreID <catalog ID>`,
/// and the Now Playing row then shows that song as if Music were playing it,
/// because the simulator has no Music app. Its title, artist, album and cover
/// come from Apple's catalog while the test runs, so the pictures show a
/// real song and nothing of it is committed.
@MainActor
enum LabSong {
    static var storeID: String? {
        let id = UserDefaults.standard.string(forKey: "labStoreID") ?? ""
        return id.isEmpty ? nil : id
    }

    private(set) static var track: Track?
    private(set) static var image: UIImage?

    /// Looks the song and its cover up once, and writes a line either way.
    static func load() async {
        guard let id = storeID, track == nil,
              let lookup = URL(string: "https://itunes.apple.com/lookup?id=\(id)&country=us")
        else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: lookup)
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let song = (json["results"] as? [[String: Any]])?.first,
                  let title = song["trackName"] as? String,
                  let artist = song["artistName"] as? String
            else {
                LogFile.write("[lab] the catalog has no song \(id)")
                return
            }
            var jpeg: Data?
            if let small = song["artworkUrl100"] as? String,
               let url = URL(string: small.replacingOccurrences(of: "100x100bb", with: "600x600bb")) {
                let (cover, _) = try await URLSession.shared.data(from: url)
                if let picture = UIImage(data: cover) {
                    image = picture
                    jpeg = picture.jpegData(compressionQuality: 0.8)
                }
            }
            track = Track(
                title: title,
                artist: artist,
                album: song["collectionName"] as? String ?? "",
                duration: (song["trackTimeMillis"] as? Double ?? 0) / 1000,
                elapsed: 42,
                storeID: id,
                artworkJPEG: jpeg,
                explicit: (song["trackExplicitness"] as? String) == "explicit"
            )
            LogFile.write("[lab] showing \(title) by \(artist), store ID \(id), \(image == nil ? "with no cover" : "with its cover")")
        } catch {
            LogFile.write("[lab] the catalog lookup for \(id) failed: \(error)")
        }
    }
}
