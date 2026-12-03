import Foundation
import AVFoundation
import CryptoKit

enum MetadataReader {
    static let audioExtensions: Set<String> = [
        "mp3", "m4a", "aac", "flac", "wav", "aif", "aiff", "caf", "alac"
    ]

    static func makeTrack(
        url: URL,
        folderID: UUID?,
        folderName: String
    ) async -> Track? {
        let ext = url.pathExtension.lowercased()
        guard audioExtensions.contains(ext) else { return nil }

        let asset = AVURLAsset(url: url)
        var duration: Double = 0
        if let value = try? await asset.load(.duration) {
            duration = value.seconds.isFinite ? value.seconds : 0
        }

        var title = ""
        var artist = ""
        var album = ""
        var artworkFile: String?
        var lyricsText: String?

        if let items = try? await asset.load(.commonMetadata) {
            for item in items {
                guard let key = item.commonKey else { continue }
                if key == .commonKeyTitle {
                    if let value = try? await item.load(.stringValue), !value.isEmpty {
                        title = value
                    }
                } else if key == .commonKeyArtist {
                    if let value = try? await item.load(.stringValue), !value.isEmpty {
                        artist = value
                    }
                } else if key == .commonKeyAlbumName {
                    if let value = try? await item.load(.stringValue), !value.isEmpty {
                        album = value
                    }
                } else if key == .commonKeyArtwork {
                    if let data = try? await item.load(.dataValue),
                       let stored = storeArtwork(data) {
                        artworkFile = stored
                    }
                }
            }
        }

        let baseName = url.deletingPathExtension().lastPathComponent
        if title.isEmpty {
            if let separator = baseName.range(of: " - ") {
                if artist.isEmpty {
                    artist = String(baseName[..<separator.lowerBound])
                        .trimmingCharacters(in: .whitespaces)
                }
                title = String(baseName[separator.upperBound...])
                    .trimmingCharacters(in: .whitespaces)
            } else {
                title = baseName
            }
        }
        title = clean(title)
        artist = clean(artist)
        album = clean(album)

        let sidecar = url.deletingPathExtension().appendingPathExtension("lrc")
        if let text = try? String(contentsOf: sidecar, encoding: .utf8), !text.isEmpty {
            lyricsText = text
        }

        if lyricsText == nil, let all = try? await asset.load(.metadata) {
            for item in all {
                let id = item.identifier
                if id == .id3MetadataUnsynchronizedLyric || id == .iTunesMetadataLyrics {
                    if let value = try? await item.load(.stringValue), !value.isEmpty {
                        lyricsText = value
                        break
                    }
                }
            }
        }

        var lyricsFile: String?
        if let text = lyricsText, !text.isEmpty {
            let name = "\(UUID().uuidString).lrc"
            try? text.data(using: .utf8)?.write(to: AppPaths.lyrics.appendingPathComponent(name))
            lyricsFile = name
        }

        return Track(
            url: url,
            title: title,
            artist: artist,
            album: album,
            duration: duration,
            artworkFile: artworkFile,
            lyricsFile: lyricsFile,
            folderID: folderID,
            folderName: folderName,
            fileExtension: ext
        )
    }

    private static func clean(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\u{0}", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func storeArtwork(_ data: Data) -> String? {
        guard !data.isEmpty else { return nil }
        let digest = SHA256.hash(data: data)
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        let name = String(hex.prefix(24)) + ".img"
        let url = AppPaths.artwork.appendingPathComponent(name)
        if !FileManager.default.fileExists(atPath: url.path) {
            try? data.write(to: url, options: .atomic)
        }
        return name
    }
}
