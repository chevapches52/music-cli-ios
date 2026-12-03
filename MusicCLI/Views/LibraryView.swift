import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerEngine

    @State private var search = ""
    @State private var mode: Mode = .tracks
    @State private var sortMode: SortMode = .title
    @State private var showImporter = false

    enum Mode: String, CaseIterable, Identifiable {
        case tracks = "Треки"
        case albums = "Альбомы"
        case folders = "Папки"
        var id: String { rawValue }
    }

    enum SortMode: String, CaseIterable, Identifiable {
        case title = "По названию"
        case artist = "По исполнителю"
        case added = "Сначала новые"
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header

                    if library.tracks.isEmpty, !library.isScanning {
                        EmptyStateView(
                            icon: "folder.badge.plus",
                            title: "Библиотека пуста",
                            message: "Добавь папку с музыкой из «Файлов» — приложение просканирует её и подтянет обложки, теги и тексты .lrc.",
                            actionTitle: "Добавить папку",
                            action: { showImporter = true }
                        )
                    } else {
                        SearchField(text: $search, placeholder: "Треки, исполнители, альбомы")
                        Picker("Раздел", selection: $mode) {
                            ForEach(Mode.allCases) { item in
                                Text(item.rawValue).tag(item)
                            }
                        }
                        .pickerStyle(.segmented)

                        content
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .background(Theme.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .refreshable {
                await MainActor.run { library.rescan() }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.folder],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first { library.addFolder(from: url) }
                case .failure(let error):
                    library.lastError = error.localizedDescription
                }
            }
            .alert(
                "Ошибка",
                isPresented: Binding(
                    get: { library.lastError != nil },
                    set: { newValue in if !newValue { library.lastError = nil } }
                )
            ) {
                Button("Ок", role: .cancel) { library.lastError = nil }
            } message: {
                Text(library.lastError ?? "")
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Библиотека")
                    .font(.system(size: 32, weight: .bold))
                Text(subtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
            }

            Spacer(minLength: 0)

            if library.isScanning {
                ProgressView()
                    .tint(.white)
            }

            Button {
                showImporter = true
            } label: {
                Image(systemName: "folder.badge.plus")
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Theme.surface))
            }
            .buttonStyle(.plain)

            Menu {
                Picker("Сортировка", selection: $sortMode) {
                    ForEach(SortMode.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                Divider()
                Button("Пересканировать") { library.rescan() }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Theme.surface))
            }
            .buttonStyle(.plain)
        }
    }

    private var subtitle: String {
        if library.isScanning {
            let total = library.scanTotal
            return total > 0
                ? "Сканирование \(library.scanDone) из \(total)"
                : "Сканирование…"
        }
        return "\(library.tracks.count) треков · \(library.folders.count) папок"
    }

    @ViewBuilder
    private var content: some View {
        switch mode {
        case .tracks:
            tracksList
        case .albums:
            albumsGrid
        case .folders:
            foldersList
        }
    }

    private var filteredTracks: [Track] {
        var list = library.tracks
        if !search.trimmingCharacters(in: .whitespaces).isEmpty {
            let query = search.lowercased()
            list = list.filter {
                $0.title.lowercased().contains(query)
                    || $0.artist.lowercased().contains(query)
                    || $0.album.lowercased().contains(query)
            }
        }
        switch sortMode {
        case .title:
            list.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        case .artist:
            list.sort { $0.displayArtist.localizedCaseInsensitiveCompare($1.displayArtist) == .orderedAscending }
        case .added:
            list.sort { $0.addedAt > $1.addedAt }
        }
        return list
    }

    private var tracksList: some View {
        LazyVStack(spacing: 2) {
            if filteredTracks.isEmpty {
                Text("Ничего не найдено")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.vertical, 30)
            } else {
                ForEach(filteredTracks) { track in
                    Button {
                        player.play(track, in: filteredTracks)
                    } label: {
                        TrackRow(track: track, isCurrent: player.current?.id == track.id)
                    }
                    .buttonStyle(.plain)
                    Divider().overlay(Theme.separator)
                }
            }
        }
    }

    private var albumsGrid: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 150), spacing: 14)],
            alignment: .leading,
            spacing: 18
        ) {
            ForEach(filteredAlbums) { album in
                NavigationLink {
                    AlbumDetailView(album: album)
                } label: {
                    VStack(alignment: .leading, spacing: 7) {
                        Color.clear
                            .aspectRatio(1, contentMode: .fit)
                            .overlay(
                                ArtworkView(fileName: album.artworkFile, cornerRadius: 14, symbolScale: 0.3)
                            )
                        Text(album.title)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(album.artist)
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var filteredAlbums: [Album] {
        guard !search.trimmingCharacters(in: .whitespaces).isEmpty else {
            return library.albums
        }
        let query = search.lowercased()
        return library.albums.filter {
            $0.title.lowercased().contains(query) || $0.artist.lowercased().contains(query)
        }
    }

    private var foldersList: some View {
        VStack(spacing: 8) {
            ForEach(library.folders) { folder in
                NavigationLink {
                    FolderDetailView(folder: folder)
                } label: {
                    HStack(spacing: 13) {
                        Image(systemName: "folder.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 30)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(folder.name)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text("\(library.tracks(in: folder).count) треков")
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.textSecondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .padding(13)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Theme.surface)
                    )
                }
                .buttonStyle(.plain)
            }

            if !library.importedTracks.isEmpty {
                NavigationLink {
                    ImportedDetailView()
                } label: {
                    HStack(spacing: 13) {
                        Image(systemName: "tray.and.arrow.down.fill")
                            .font(.system(size: 19))
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 30)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Импорт")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                            Text("\(library.importedTracks.count) треков")
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.textSecondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .padding(13)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Theme.surface)
                    )
                }
                .buttonStyle(.plain)
            }

            if library.folders.isEmpty, library.importedTracks.isEmpty {
                EmptyStateView(
                    icon: "folder",
                    title: "Папок пока нет",
                    message: "Добавь папку с музыкой, чтобы она появилась здесь.",
                    actionTitle: "Добавить папку",
                    action: { showImporter = true }
                )
            }
        }
    }
}

struct AlbumDetailView: View {
    let album: Album

    @EnvironmentObject private var player: PlayerEngine

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .bottom, spacing: 16) {
                    ArtworkView(fileName: album.artworkFile, cornerRadius: 18, symbolScale: 0.25)
                        .frame(width: 128, height: 128)
                        .shadow(color: .black.opacity(0.4), radius: 18, y: 10)

                    VStack(alignment: .leading, spacing: 5) {
                        Text(album.title)
                            .font(.system(size: 22, weight: .bold))
                            .lineLimit(3)
                        Text(album.artist)
                            .font(.system(size: 15))
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(2)
                        Text("\(album.tracks.count) треков")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Spacer(minLength: 0)
                }

                Button {
                    if let first = album.tracks.first {
                        player.play(first, in: album.tracks)
                    }
                } label: {
                    Label("Играть альбом", systemImage: "play.fill")
                }
                .buttonStyle(PrimaryButtonStyle())

                LazyVStack(spacing: 2) {
                    ForEach(album.tracks) { track in
                        Button {
                            player.play(track, in: album.tracks)
                        } label: {
                            TrackRow(
                                track: track,
                                isCurrent: player.current?.id == track.id,
                                showsArtwork: false
                            )
                        }
                        .buttonStyle(.plain)
                        Divider().overlay(Theme.separator)
                    }
                }
            }
            .padding(18)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(album.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct FolderDetailView: View {
    let folder: LibraryFolder

    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerEngine

    var body: some View {
        let tracks = library.tracks(in: folder)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 14) {
                    Image(systemName: "folder.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(Color.accentColor)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(folder.name)
                            .font(.system(size: 22, weight: .bold))
                        Text("\(tracks.count) треков")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Spacer()
                }

                if let first = tracks.first {
                    Button {
                        player.play(first, in: tracks)
                    } label: {
                        Label("Играть папку", systemImage: "play.fill")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }

                LazyVStack(spacing: 2) {
                    ForEach(tracks) { track in
                        Button {
                            player.play(track, in: tracks)
                        } label: {
                            TrackRow(track: track, isCurrent: player.current?.id == track.id)
                        }
                        .buttonStyle(.plain)
                        Divider().overlay(Theme.separator)
                    }
                }
            }
            .padding(18)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(folder.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ImportedDetailView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerEngine

    var body: some View {
        let tracks = library.importedTracks
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 14) {
                    Image(systemName: "tray.and.arrow.down.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(Color.accentColor)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Импорт")
                            .font(.system(size: 22, weight: .bold))
                        Text("\(tracks.count) треков")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Spacer()
                }

                LazyVStack(spacing: 2) {
                    ForEach(tracks) { track in
                        Button {
                            player.play(track, in: tracks)
                        } label: {
                            TrackRow(track: track, isCurrent: player.current?.id == track.id)
                        }
                        .buttonStyle(.plain)
                        Divider().overlay(Theme.separator)
                    }
                }
            }
            .padding(18)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Импорт")
        .navigationBarTitleDisplayMode(.inline)
    }
}
