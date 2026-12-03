import SwiftUI

struct QueueView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var player: PlayerEngine

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Очередь")
                            .font(.system(size: 20, weight: .bold))
                        Text("\(player.queue.count) треков")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.textSecondary)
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
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 10)

                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(player.queue.indices, id: \.self) { index in
                            Button {
                                player.play(player.queue[index])
                            } label: {
                                HStack(spacing: 12) {
                                    Text("\(index + 1)")
                                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                                        .foregroundStyle(Theme.textSecondary)
                                        .frame(width: 22, alignment: .trailing)
                                    TrackRow(
                                        track: player.queue[index],
                                        isCurrent: player.current?.id == player.queue[index].id,
                                        showsArtwork: false
                                    )
                                    if player.current?.id == player.queue[index].id {
                                        Image(systemName: "waveform")
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(Color.accentColor)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            Divider().overlay(Theme.separator)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 30)
                }
            }
        }
    }
}
