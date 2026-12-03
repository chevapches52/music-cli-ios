import SwiftUI

struct MiniPlayerView: View {
    @EnvironmentObject private var player: PlayerEngine
    var onOpen: () -> Void

    var body: some View {
        if let track = player.current {
            VStack(spacing: 0) {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.12))
                        Capsule()
                            .fill(Color.accentColor)
                            .frame(width: max(0, proxy.size.width * progress))
                    }
                }
                .frame(height: 2)
                .padding(.horizontal, 14)

                HStack(spacing: 12) {
                    ArtworkView(fileName: track.artworkFile, cornerRadius: 8)
                        .frame(width: 42, height: 42)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title)
                            .font(.system(size: 14, weight: .semibold))
                            .lineLimit(1)
                        Text(track.displayArtist)
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    Button {
                        player.togglePlayPause()
                    } label: {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.plain)

                    Button {
                        player.next()
                    } label: {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .frame(width: 32, height: 34)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
            }
            .background(.ultraThinMaterial)
            .overlay(alignment: .top) {
                Rectangle().fill(Theme.separator).frame(height: 1)
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: onOpen)
        }
    }

    private var progress: CGFloat {
        guard player.duration > 0 else { return 0 }
        return CGFloat(min(1, max(0, player.position / player.duration)))
    }
}
