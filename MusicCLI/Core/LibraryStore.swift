import Foundation
import Combine

@MainActor
final class LibraryStore: ObservableObject {
    @Published private(set) var folders: [LibraryFolder] = []
    @Published private(set) var tracks: [Track] = []
    @Published private(set) var isScanning = false
    @Published private(set) var scanDone = 0
    @Published private(set) var scanTotal = 0
    @Published var lastError: String?

    private var roots: [UUID: URL] = [:]
    private var didLoad = false

    init() {
        AppPaths.prepare()
        load()
    }

    // MARK: - Derived data

    var albums: [Album] {
        var grouped: [String: [Track]] = [:]
        for track in tracks {
            let key = "\(track.displayArtist)|\(track.displayAlbum)"
            grouped[key, default: []].append(track)
        }
        return grouped.map { _, value in
            let sorted = value.sorted {
                if $0.artist == $1.artist {
                    return $0.album == $1.album ? $0.title < $1.title : $0.album < $1.album
                }
                return $0.artist < $1.artist
            }
            return Album(
                title: sorted.first?.displayAlbum ?? "Без альбома",
                artist: sorted.first?.displayArtist ?? "Неизвестный исполнитель",
                tracks: sorted
            )
        }
        .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    var importedTracks: [Track] {
        tracks.filter { $0.folderID == nil }
    }

    func tracks(in folder: LibraryFolder) -> [Track] {
        tracks.filter { $0.folderID == folder.id }
    }

    func artworkURL(fileName: String?) -> URL? {
        guard let fileName else { return nil }
        return AppPaths.artwork.appendingPathComponent(fileName)
    }

    // MARK: - Folders

    func addFolder(from url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        do {
            let bookmark = try url.bookmarkData(
                options: .minimalBookmark,
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            var folder = LibraryFolder(
                path: url.path,
                name: url.lastPathComponent,
                bookmark: bookmark
            )
            folder.name = folder.name.isEmpty ? "Музыка" : folder.name
            folders.append(folder)
            roots[folder.id] = url
            save()
            rescan()
        } catch {
            if access { url.stopAccessingSecurityScopedResource() }
            lastError = "Не удалось получить доступ к папке: \(error.localizedDescription)"
        }
    }

    func removeFolder(_ folder: LibraryFolder) {
        roots[folder.id]?.stopAccessingSecurityScopedResource()
        roots.removeValue(forKey: folder.id)
        folders.removeAll { $0.id == folder.id }
        tracks.removeAll { $0.folderID == folder.id }
        save()
    }

    // MARK: - Import from Files

    func handleIncoming(url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }

        let fm = FileManager.default
        var destination = AppPaths.imports.appendingPathComponent(url.lastPathComponent)
        var counter = 2
        while fm.fileExists(atPath: destination.path) {
            let base = url.deletingPathExtension().lastPathComponent
            let ext = url.pathExtension
            destination = AppPaths.imports
                .appendingPathComponent("\(base) \(counter)")
                .appendingPathExtension(ext)
            counter += 1
        }
        do {
            try fm.copyItem(at: url, to: destination)
            rescan()
        } catch {
            lastError = "Не удалось импортировать файл: \(error.localizedDescription)"
        }
    }

    // MARK: - Scanning

    func rescan() {
        guard !isScanning else { return }
        isScanning = true
        scanDone = 0
        scanTotal = 0

        let foldersSnapshot = folders
        let rootsSnapshot = roots
        let previousTracks = tracks.reduce(into: [String: Track]()) { result, track in
            result[track.url.standardizedFileURL.path] = track
        }

        Task {
            var result = await Self.scan(
                folders: foldersSnapshot,
                roots: rootsSnapshot
            ) { done, total in
                Task { @MainActor [weak self] in
                    self?.scanDone = done
                    self?.scanTotal = total
                }
            }

            for index in result.indices {
                let path = result[index].url.standardizedFileURL.path
                if let old = previousTracks[path] {
                    result[index].id = old.id
                    result[index].addedAt = old.addedAt
                }
            }

            self.tracks = result
            self.isScanning = false
            self.save()
        }
    }

    nonisolated static func scan(
        folders: [LibraryFolder],
        roots: [UUID: URL],
        progress: @escaping (Int, Int) -> Void
    ) async -> [Track] {
        let fm = FileManager.default
        var activeRoots: [URL] = []
        for root in roots.values {
            if root.startAccessingSecurityScopedResource() {
                activeRoots.append(root)
            }
        }
        defer {
            for root in activeRoots {
                root.stopAccessingSecurityScopedResource()
            }
        }

        var entries: [(url: URL, folderID: UUID?, folderName: String)] = []
        var seen = Set<String>()

        func collect(from root: URL, folderID: UUID?, folderName: String) {
            guard let enumerator = fm.enumerator(
                at: root,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            ) else { return }

            for case let fileURL as URL in enumerator {
                guard let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey]),
                      values.isRegularFile == true else { continue }
                let ext = fileURL.pathExtension.lowercased()
                guard MetadataReader.audioExtensions.contains(ext) else { continue }
                let path = fileURL.standardizedFileURL.path
                guard !seen.contains(path) else { continue }
                seen.insert(path)
                entries.append((fileURL, folderID, folderName))
            }
        }

        for folder in folders {
            guard let root = roots[folder.id] else { continue }
            collect(from: root, folderID: folder.id, folderName: folder.name)
        }
        collect(from: AppPaths.imports, folderID: nil, folderName: "Импорт")
        collect(from: AppPaths.documents, folderID: nil, folderName: "Файлы")

        let total = entries.count
        progress(0, total)
        guard total > 0 else { return [] }

        var result: [Track] = []
        let batchSize = 8
        var index = 0

        while index < total {
            let end = min(index + batchSize, total)
            let batch = Array(entries[index..<end])
            let batchTracks = await withTaskGroup(of: Track?.self) { group -> [Track] in
                for entry in batch {
                    group.addTask {
                        await MetadataReader.makeTrack(
                            url: entry.url,
                            folderID: entry.folderID,
                            folderName: entry.folderName
                        )
                    }
                }
                var collected: [Track] = []
                for await track in group {
                    if let track {
                        collected.append(track)
                    }
                }
                return collected
            }
            result.append(contentsOf: batchTracks)
            index = end
            progress(index, total)
        }

        return result.sorted {
            $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
        }
    }

    // MARK: - Persistence

    private func load() {
        guard !didLoad else { return }
        didLoad = true

        guard let data = try? Data(contentsOf: AppPaths.libraryFile),
              let payload = try? JSONDecoder().decode(LibraryPayload.self, from: data) else {
            tracks = []
            rescan()
            return
        }

        folders = payload.folders
        tracks = payload.tracks

        for folder in folders {
            guard let url = Self.resolve(bookmark: folder.bookmark) else { continue }
            _ = url.startAccessingSecurityScopedResource()
            roots[folder.id] = url
        }

        rescan()
    }

    private func save() {
        let payload = LibraryPayload(folders: folders, tracks: tracks)
        guard let data = try? JSONEncoder().encode(payload) else { return }
        try? data.write(to: AppPaths.libraryFile, options: .atomic)
    }

    nonisolated private static func resolve(bookmark: Data) -> URL? {
        var stale = false
        return try? URL(
            resolvingBookmarkData: bookmark,
            options: [.withoutUI],
            relativeTo: nil,
            bookmarkDataIsStale: &stale
        )
    }
}
