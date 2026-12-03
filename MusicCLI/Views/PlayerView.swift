import SwiftUI
import AVKit
import UIKit

struct AirPlayButton: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.tintColor = .white
        view.activeTintColor = .white
        view.prioritizesVideoDevices = false
        return view
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}

struct PlayerView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var player: PlayerEngine
    @EnvironmentObject private var settings: AppSettings

    @State private var showLyrics = false
    @State private var showQueue = false
    @State private var dragValue: Double?

    var body: some View {
        ZStack {
            background

            if let track = player.current {
                VStack(spacing: 0) {
                    topBar

                    Spacer(minLength: 8)

                    ArtworkView(
                        fileName: track.artworkFile,
                        cornerRadius: 26,
                        symbolScale: 0.22
                    )
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: 330)
                    .frame(maxWidth: .infinity)
                    .shadow(color: .black.opacity(0.55), radius: 30, y: 18)
                    .scaleEffect(player.isPlaying ? 1 : 0.94)
                    .animation(.spring(response: 0.45, dampingFraction: 0.8), value: player.isPlaying)

                    Spacer(minLength: 14)

                    VStack(spacing: 5) {
                        Text(track.title)
                            .font(.system(size: 23, weight: .bold))
                            .lineLimit(1)
                        Text(track.displayArtist)
                            .font(.system(size: 15))
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 8)

                    if player.visualizerOn {
                        VisualizerView(levels: player.spectrum, color: settings.accent.color)
                            .padding(.horizontal, 12)
                            .padding(.top, 12)
                            .transition(.opacity)
                    }

                    seekSection
                        .padding(.top, 12)

                    controls
                        .padding(.top, 12)

                    bottomBar
                        .padding(.top, 16)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 14)
            } else {
                EmptyStateView(
                    icon: "music.note",
                    title: "Ничего не играет",
                    message: "Выбери трек в библиотеке или включи радио."
                )
                .overlay(alignment: .topTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 16, weight: .semibold))
                            .frame(width: 38, height: 38)
                            .background(Circle().fill(Theme.surface))
                    }
                    .buttonStyle(.plain)
                    .padding(20)
                }
            }
        }
        .sheet(isPresented: $showLyrics) {
            LyricsView()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showQueue) {
            QueueView()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .alert(
            "Плеер",
            isPresented: Binding(
                get: { player.errorMessage != nil },
                set: { newValue in if !newValue { player.errorMessage = nil } }
            )
        ) {
            Button("Ок", role: .cancel) { player.errorMessage = nil }
        } message: {
            Text(player.errorMessage ?? "")
        }
    }

    private var background: some View {
        ZStack {
            if let image = ArtworkCache.shared.image(named: player.current?.artworkFile) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .blur(radius: 70)
                    .opacity(0.55)
            } else {
                settings.accent.glow
                    .opacity(0.7)
            }

            LinearGradient(
                colors: [
                    Color.black.opacity(0.25),
                    Theme.background.opacity(0.9),
                    Theme.background
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .ignoresSafeArea()
    }

    private var topBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Theme.surface))
            }
            .buttonStyle(.plain)

            Spacer()

            Text("СЕЙЧАС ИГРАЕТ")
                .font(.system(size: 10, weight: .bold))
                .tracking(1.6)
                .foregroundStyle(Theme.textSecondary)

            Spacer()

            Menu {
                Button {
                    showQueue = true
                } label: {
                    Label("Очередь", systemImage: "list.bullet")
                }
                Button {
                    player.stopAndClear()
                    dismiss()
                } label: {
                    Label("Остановить", systemImage: "stop.fill")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Theme.surface))
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 8)
    }

    private var seekSection: some View {
        VStack(spacing: 2) {
            Slider(
                value: Binding(
                    get: { dragValue ?? player.position },
                    set: { dragValue = $0 }
                ),
                in: 0...seekUpperBound,
                onEditingChanged: { editing in
                    if !editing, let value = dragValue {
                        player.seek(to: value)
                        dragValue = nil
                    }
                }
            )
            .tint(settings.accent.color)

            HStack {
                Text(timeText(dragValue ?? player.position))
                Spacer()
                Text(timeText(player.duration))
            }
            .font(.system(size: 11, weight: .medium).monospacedDigit())
            .foregroundStyle(Theme.textSecondary)
        }
    }

    private var controls: some View {
        HStack(spacing: 0) {
            Button {
                player.shuffle.toggle()
            } label: {
                Image(systemName: "shuffle")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(player.shuffle ? settings.accent.color : Color.white.opacity(0.7))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                player.previous()
            } label: {
                Image(systemName: "backward.fill")
                    .font(.system(size: 24))
                    .frame(width: 48, height: 48)
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                player.togglePlayPause()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 29, weight: .bold))
                    .foregroundStyle(.black)
                    .frame(width: 74, height: 74)
                    .background(Circle().fill(settings.accent.color))
                    .shadow(color: settings.accent.color.opacity(0.4), radius: 18, y: 6)
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                player.next()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 24))
                    .frame(width: 48, height: 48)
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                switch player.repeatMode {
                case .off: player.repeatMode = .all
                case .all: player.repeatMode = .one
                case .one: player.repeatMode = .off
                }
            } label: {
                Image(systemName: player.repeatMode.icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(player.repeatMode == .off ? Color.white.opacity(0.7) : settings.accent.color)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
        }
    }

    private var bottomBar: some View {
        HStack {
            smallButton(icon: "text.quote", title: "Текст", active: false) {
                showLyrics = true
            }
            smallButton(icon: "list.bullet", title: "Очередь", active: false) {
                showQueue = true
            }
            smallButton(
                icon: "waveform",
                title: "Спектр",
                active: player.visualizerOn
            ) {
                withAnimation(.easeInOut(duration: 0.2)) {
                    player.visualizerOn.toggle()
                }
            }
            VStack(spacing: 4) {
                AirPlayButton()
                    .frame(width: 26, height: 26)
                Text("AirPlay")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func smallButton(
        icon: String,
        title: String,
        active: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .medium))
                Text(title)
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundStyle(active ? settings.accent.color : Color.white.opacity(0.72))
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }

    private var seekUpperBound: Double {
        guard player.duration.isFinite, player.duration > 0 else { return 0.1 }
        return player.duration
    }

    private func timeText(_ value: Double) -> String {
        guard value.isFinite, value >= 0 else { return "0:00" }
        let total = Int(value.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
