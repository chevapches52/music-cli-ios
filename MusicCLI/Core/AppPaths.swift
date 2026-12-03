import Foundation

enum AppPaths {
    static let appSupport: URL = FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]

    static let base: URL = appSupport.appendingPathComponent("MusicCLI", isDirectory: true)
    static let artwork: URL = base.appendingPathComponent("Artwork", isDirectory: true)
    static let lyrics: URL = base.appendingPathComponent("Lyrics", isDirectory: true)

    static let documents: URL = FileManager.default
        .urls(for: .documentDirectory, in: .userDomainMask)[0]
    static let imports: URL = documents.appendingPathComponent("Imported", isDirectory: true)

    static let libraryFile: URL = base.appendingPathComponent("library.json")

    static func prepare() {
        for directory in [base, artwork, lyrics, imports] {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
    }
}
