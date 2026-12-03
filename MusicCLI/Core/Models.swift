import Foundation

struct Track: Identifiable, Codable, Hashable {
    var id: UUID
    var url: URL
    var title: String
    var artist: String
    var album: String
    var duration: Double
    var artworkFile: String?
    var lyricsFile: String?
    var folderID: UUID?
    var folderName: String
    var fileExtension: String
    var addedAt: Date

    init(
        id: UUID = UUID(),
        url: URL,
        title: String,
        artist: String,
        album: String,
        duration: Double,
        artworkFile: String? = nil,
        lyricsFile: String? = nil,
        folderID: UUID? = nil,
        folderName: String,
        fileExtension: String,
        addedAt: Date = Date()
    ) {
        self.id = id
        self.url = url
        self.title = title
        self.artist = artist
        self.album = album
        self.duration = duration
        self.artworkFile = artworkFile
        self.lyricsFile = lyricsFile
        self.folderID = folderID
        self.folderName = folderName
        self.fileExtension = fileExtension
        self.addedAt = addedAt
    }

    var displayArtist: String {
        artist.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Неизвестный исполнитель" : artist
    }

    var displayAlbum: String {
        album.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Без альбома" : album
    }

    var durationText: String {
        guard duration.isFinite, duration > 0 else { return "--:--" }
        let total = Int(duration.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

struct LibraryFolder: Identifiable, Codable, Hashable {
    var id: UUID
    var path: String
    var name: String
    var bookmark: Data
    var addedAt: Date

    init(id: UUID = UUID(), path: String, name: String, bookmark: Data, addedAt: Date = Date()) {
        self.id = id
        self.path = path
        self.name = name
        self.bookmark = bookmark
        self.addedAt = addedAt
    }
}

struct Album: Identifiable, Hashable {
    var id: String { "\(artist)|\(title)" }
    var title: String
    var artist: String
    var tracks: [Track]

    var artworkFile: String? {
        tracks.first(where: { $0.artworkFile != nil })?.artworkFile
    }

    var duration: Double {
        tracks.reduce(0) { $0 + $1.duration }
    }
}

struct RadioStation: Identifiable, Hashable {
    var id: String { url.absoluteString }
    var name: String
    var detail: String
    var url: URL
    var group: String
    var isHiRes: Bool

    init(name: String, detail: String, url: String, group: String, isHiRes: Bool = false) {
        self.name = name
        self.detail = detail
        self.url = URL(string: url)!
        self.group = group
        self.isHiRes = isHiRes
    }
}

struct LibraryPayload: Codable {
    var folders: [LibraryFolder]
    var tracks: [Track]
}
