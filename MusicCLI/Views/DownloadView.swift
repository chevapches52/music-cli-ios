import SwiftUI
import UIKit

struct DownloadView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var settings: AppSettings

    @State private var link = ""
    @State private var isWorking = false
    @State private var status: String?
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Загрузка")
                            .font(.system(size: 32, weight: .bold))
                        Text("Аудио по ссылке через cobalt")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.textSecondary)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Ссылка")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)

                        TextField("https://…", text: $link, axis: .vertical)
                            .lineLimit(2...4)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Theme.surface)
                            )

                        HStack(spacing: 10) {
                            Button {
                                if let pasted = UIPasteboard.general.string {
                                    link = pasted
                                }
                            } label: {
                                Label("Вставить", systemImage: "doc.on.clipboard")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(Theme.textSecondary)
                            }
                            .buttonStyle(.plain)

                            Spacer()

                            Button {
                                start()
                            } label: {
                                HStack(spacing: 7) {
                                    if isWorking {
                                        ProgressView().tint(.black)
                                    } else {
                                        Image(systemName: "arrow.down.circle.fill")
                                    }
                                    Text(isWorking ? "Работаю…" : "Скачать")
                                }
                            }
                            .buttonStyle(PrimaryButtonStyle())
                            .disabled(isWorking || link.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            .opacity(isWorking || link.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.55 : 1)
                        }
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Theme.surface)
                    )

                    if let status {
                        HStack(spacing: 10) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Color.accentColor)
                            Text(status)
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.textSecondary)
                        }
                        .padding(.horizontal, 4)
                    }

                    if let errorText {
                        Text(errorText)
                            .font(.system(size: 13))
                            .foregroundStyle(Color(red: 1.0, green: 0.45, blue: 0.42))
                            .padding(.horizontal, 4)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Как это работает")
                            .font(.system(size: 14, weight: .semibold))
                        Text("Приложение отправляет ссылку на твой cobalt-сервер, получает прямой адрес аудио и скачивает файл в папку «Импорт». Дальше трек сразу появляется в библиотеке.")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.textSecondary)
                        Text("Сервер: \(settings.cobaltServer)")
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(Theme.textSecondary.opacity(0.8))
                            .lineLimit(2)
                        Text("Поддерживаются YouTube, SoundCloud и другие сервисы, которые умеет выбранный cobalt. Скачивай только тот контент, на который у тебя есть право.")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.textSecondary.opacity(0.75))
                    }
                    .padding(.horizontal, 4)
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .background(Theme.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private func start() {
        let target = link.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !target.isEmpty, !isWorking else { return }
        isWorking = true
        status = nil
        errorText = nil

        Task {
            do {
                status = "Получаю ссылку на аудио…"
                let resolved = try await CobaltClient.resolve(link: target, server: settings.cobaltServer)
                status = "Скачиваю файл…"
                let file = try await CobaltClient.download(resolved.url, suggestedTitle: resolved.title)
                status = "Сохранено: \(file.lastPathComponent)"
                link = ""
                isWorking = false
                library.rescan()
            } catch {
                errorText = error.localizedDescription
                isWorking = false
                status = nil
            }
        }
    }
}
