import SwiftUI

struct LyricsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var player: PlayerEngine
    @EnvironmentObject private var settings: AppSettings

    @State private var lines: [LyricLine] = []
    @State private var isLoading = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 8)

                if isLoading {
                    Spacer()
                    ProgressView().tint(.white)
                    Spacer()
                } else if lines.isEmpty {
                    Spacer()
                    VStack(spacing: 10) {
                        Image(systemName: "text.quote")
                            .font(.system(size: 34, weight: .light))
                            .foregroundStyle(Theme.textSecondary)
                        Text("Текст не найден")
                            .font(.system(size: 17, weight: .semibold))
                        Text(settings.onlineLyrics
                             ? "Ни встроенного текста, ни .lrc рядом с файлом, ни совпадения на lrclib.net."
                             : "Включи поиск текстов в настройках или положи .lrc рядом с аудиофайлом.")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 30)
                    }
                    Spacer()
                } else {
                    lyricsScroll
                }
            }
        }
        .task(id: player.current?.id) {
            await reload()
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Текст")
                    .font(.system(size: 20, weight: .bold))
                if let track = player.current {
                    Text("\(track.title) · \(track.displayArtist)")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer()
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(Theme.surface))
            }
            .buttonStyle(.plain)
        }
    }

    private var lyricsScroll: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    ForEach(lines.indices, id: \.self) { index in
                        Text(lines[index].text)
                            .font(.system(size: index == currentIndex ? 20 : 17,
                                          weight: index == currentIndex ? .bold : .medium))
                            .foregroundStyle(index == currentIndex ? Color.white : Theme.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .id(lines[index].id)
                            .animation(.easeInOut(duration: 0.25), value: currentIndex)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 40)
                .padding(.bottom, 140)
            }
            .onChange(of: currentIndex) { index in
                guard let index, lines.indices.contains(index) else { return }
                withAnimation(.easeInOut(duration: 0.4)) {
                    proxy.scrollTo(lines[index].id, anchor: .center)
                }
            }
        }
    }

    private var currentIndex: Int? {
        guard !lines.isEmpty else { return nil }
        var result: Int?
        for (index, line) in lines.enumerated() {
            if line.time <= player.position + 0.15 {
                result = index
            } else {
                break
            }
        }
        return result
    }

    private func reload() async {
        guard let track = player.current else {
            lines = []
            return
        }
        isLoading = true
        let loaded = await LyricsLoader.load(track: track, online: settings.onlineLyrics)
        lines = loaded
        isLoading = false
    }
}
