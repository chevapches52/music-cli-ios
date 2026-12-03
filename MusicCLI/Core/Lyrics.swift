import Foundation
import CryptoKit

struct LyricLine: Identifiable, Equatable {
    let id = UUID()
    let time: Double
    let text: String
}

enum LyricsLoader {
    static func load(track: Track, online: Bool) async -> [LyricLine] {
        if let name = track.lyricsFile {
            let url = AppPaths.lyrics.appendingPathComponent(name)
            if let text = try? String(contentsOf: url, encoding: .utf8) {
                let parsed = parse(text)
                if !parsed.isEmpty { return parsed }
            }
        }
        guard online else { return [] }
        return await fetchOnline(track: track)
    }

    static func parse(_ raw: String) -> [LyricLine] {
        var lines: [LyricLine] = []
        for rawLine in raw.components(separatedBy: .newlines) {
            var rest = rawLine.trimmingCharacters(in: .whitespaces)
            var times: [Double] = []

            while rest.hasPrefix("[") {
                guard let closing = rest.firstIndex(of: "]") else { break }
                let inside = String(rest[rest.index(after: rest.startIndex)..<closing])
                rest = String(rest[rest.index(after: closing)...])
                if let time = parseTimestamp(inside) {
                    times.append(time)
                }
            }

            let text = rest.trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty, !times.isEmpty else { continue }
            for time in times {
                lines.append(LyricLine(time: time, text: text))
            }
        }
        return lines.sorted { $0.time < $1.time }
    }

    static func parseTimestamp(_ stamp: String) -> Double? {
        var value = stamp.trimmingCharacters(in: .whitespaces)
        value = value.replacingOccurrences(of: ",", with: ".")
        let parts = value.split(separator: ":")
        guard parts.count >= 2 else { return nil }
        guard let minutes = Double(parts[0]), let seconds = Double(parts[1]) else { return nil }
        return minutes * 60 + seconds
    }

    private static func fetchOnline(track: Track) async -> [LyricLine] {
        let key = "\(track.title)|\(track.displayArtist)".data(using: .utf8) ?? Data()
        let hash = SHA256.hash(data: key).map { String(format: "%02x", $0) }.joined()
        let cacheName = "online-\(hash.prefix(24)).lrc"
        let cacheURL = AppPaths.lyrics.appendingPathComponent(cacheName)
        if let cached = try? String(contentsOf: cacheURL, encoding: .utf8) {
            let parsed = parse(cached)
            if !parsed.isEmpty { return parsed }
        }

        var components = URLComponents(string: "https://lrclib.net/api/search")
        components?.queryItems = [
            URLQueryItem(name: "track_name", value: track.title),
            URLQueryItem(name: "artist_name", value: track.displayArtist)
        ]
        guard let url = components?.url else { return [] }

        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        request.setValue("MusicCLI-iOS/1.0", forHTTPHeaderField: "User-Agent")

        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) else {
            return []
        }

        struct Item: Codable {
            let syncedLyrics: String?
        }

        guard let items = try? JSONDecoder().decode([Item].self, from: data) else { return [] }
        guard let text = items.compactMap({ $0.syncedLyrics }).first, !text.isEmpty else { return [] }

        try? text.data(using: .utf8)?.write(to: cacheURL, options: .atomic)
        return parse(text)
    }
}
