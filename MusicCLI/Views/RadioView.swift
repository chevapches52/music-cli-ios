import SwiftUI

struct RadioView: View {
    @EnvironmentObject private var radio: RadioPlayer

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header

                    if let station = radio.station {
                        nowPlayingCard(station: station)
                    }

                    ForEach(RadioStations.groups, id: \.self) { group in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(group)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Theme.textSecondary)
                                .textCase(.uppercase)
                                .padding(.leading, 4)

                            VStack(spacing: 8) {
                                ForEach(RadioStations.all.filter { $0.group == group }) { station in
                                    stationRow(station)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .background(Theme.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .alert(
                "Радио",
                isPresented: Binding(
                    get: { radio.errorMessage != nil },
                    set: { newValue in if !newValue { radio.errorMessage = nil } }
                )
            ) {
                Button("Ок", role: .cancel) { radio.errorMessage = nil }
            } message: {
                Text(radio.errorMessage ?? "")
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Радио")
                .font(.system(size: 32, weight: .bold))
            Text("Кураторские станции и прямые потоки")
                .font(.system(size: 13))
                .foregroundStyle(Theme.textSecondary)
        }
    }

    private func nowPlayingCard(station: RadioStation) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: 7, height: 7)
                    Text(radio.isPlaying ? "В ЭФИРЕ" : "ПАУЗА")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.2)
                        .foregroundStyle(Color.accentColor)
                }
                Spacer()
                Button {
                    radio.stop()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(Theme.surface))
                }
                .buttonStyle(.plain)
            }

            Text(station.name)
                .font(.system(size: 21, weight: .bold))
                .lineLimit(1)

            Text(radio.nowPlaying ?? station.detail)
                .font(.system(size: 14))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(2)

            HStack(spacing: 12) {
                Button {
                    radio.toggle()
                } label: {
                    Image(systemName: radio.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 17, weight: .bold))
                        .frame(width: 46, height: 46)
                        .background(Circle().fill(Color.accentColor))
                        .foregroundStyle(.black)
                }
                .buttonStyle(.plain)

                Text(station.detail)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.accentColor.opacity(0.22), Theme.surface],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
    }

    private func stationRow(_ station: RadioStation) -> some View {
        let isCurrent = radio.station?.id == station.id
        return Button {
            if isCurrent {
                radio.toggle()
            } else {
                radio.play(station)
            }
        } label: {
            HStack(spacing: 13) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.accentColor.opacity(isCurrent ? 0.9 : 0.5),
                                    Color.accentColor.opacity(0.12)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Image(systemName: isCurrent && radio.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 42, height: 42)

                VStack(alignment: .leading, spacing: 3) {
                    Text(station.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(station.detail)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                if station.isHiRes {
                    Text("FLAC")
                        .font(.system(size: 9, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(Color.accentColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.accentColor.opacity(0.15)))
                }
            }
            .padding(11)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isCurrent ? Theme.surfaceStrong : Theme.surface)
            )
        }
        .buttonStyle(.plain)
    }
}
