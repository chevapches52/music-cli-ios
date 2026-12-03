import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var settings: AppSettings

    @State private var showImporter = false

    private var version: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: "waveform.circle.fill")
                            .font(.system(size: 42))
                            .foregroundStyle(Color.accentColor)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Music CLI")
                                .font(.system(size: 18, weight: .bold))
                            Text("Hi-Res плеер для iPhone")
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(Theme.surface)

                Section {
                    if library.folders.isEmpty {
                        Text("Папки не добавлены")
                            .foregroundStyle(Theme.textSecondary)
                    }
                    ForEach(library.folders) { folder in
                        HStack(spacing: 12) {
                            Image(systemName: "folder.fill")
                                .foregroundStyle(Color.accentColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(folder.name)
                                    .lineLimit(1)
                                Text("\(library.tracks(in: folder).count) треков")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Theme.textSecondary)
                            }
                            Spacer()
                            Button {
                                library.removeFolder(folder)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 14))
                                    .foregroundStyle(Color(red: 1.0, green: 0.45, blue: 0.42))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Button {
                        showImporter = true
                    } label: {
                        Label("Добавить папку", systemImage: "folder.badge.plus")
                    }

                    Button {
                        library.rescan()
                    } label: {
                        Label(
                            library.isScanning ? "Сканирование…" : "Пересканировать",
                            systemImage: "arrow.clockwise"
                        )
                    }
                    .disabled(library.isScanning)
                } header: {
                    Text("Библиотека")
                } footer: {
                    Text("Папка открывается через системный выбор «Файлов». Доступ сохраняется между запусками.")
                }
                .listRowBackground(Theme.surface)

                Section {
                    Toggle("Искать тексты онлайн", isOn: $settings.onlineLyrics)
                    Toggle("Показывать спектр", isOn: $settings.visualizerEnabled)
                } header: {
                    Text("Воспроизведение")
                } footer: {
                    Text("Онлайн-тексты ищутся на lrclib.net и кэшируются. Спектр считается по FFT в реальном времени.")
                }
                .listRowBackground(Theme.surface)

                Section {
                    TextField("https://cobalt-сервер", text: $settings.cobaltServer)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .font(.system(size: 14, design: .monospaced))
                } header: {
                    Text("Загрузка по ссылке")
                } footer: {
                    Text("Нужен доступный cobalt-инстанс с включённым аудио. Публичные серверы иногда меняются или требуют ключ — тогда укажи свой. YouTube может ломаться независимо от приложения.")
                }
                .listRowBackground(Theme.surface)

                Section {
                    HStack(spacing: 14) {
                        ForEach(AccentColorOption.allCases) { option in
                            Button {
                                settings.accent = option
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(option.color)
                                        .frame(width: 30, height: 30)
                                    if settings.accent == option {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundStyle(.black)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(option.title)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Акцент")
                }
                .listRowBackground(Theme.surface)

                Section {
                    HStack {
                        Text("Версия")
                        Spacer()
                        Text(version)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Link(destination: URL(string: "https://github.com/noobsera13-hash/music-cli")!) {
                        HStack {
                            Text("Оригинальный music-cli")
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                } header: {
                    Text("О приложении")
                } footer: {
                    Text("Неофициальный iOS-порт вдохновлён music-cli. Подписывается PlumeImpactor / Sideloadly бесплатным Apple ID: сборка живёт 7 дней, затем переподписать. С платным аккаунтом — до года.")
                }
                .listRowBackground(Theme.surface)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .tint(settings.accent.color)
            .navigationTitle("Настройки")
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.folder],
                allowsMultipleSelection: false
            ) { result in
                if case .success(let urls) = result, let url = urls.first {
                    library.addFolder(from: url)
                }
            }
        }
    }
}
