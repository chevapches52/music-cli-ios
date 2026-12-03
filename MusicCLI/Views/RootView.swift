import SwiftUI

struct RootView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var player: PlayerEngine
    @EnvironmentObject private var radio: RadioPlayer

    @State private var showPlayer = false

    var body: some View {
        TabView {
            LibraryView()
                .tabItem {
                    Label("Библиотека", systemImage: "rectangle.stack.fill")
                }

            RadioView()
                .tabItem {
                    Label("Радио", systemImage: "dot.radiowaves.left.and.right")
                }

            DownloadView()
                .tabItem {
                    Label("Загрузка", systemImage: "arrow.down.circle.fill")
                }

            SettingsView()
                .tabItem {
                    Label("Настройки", systemImage: "slider.horizontal.3")
                }
        }
        .tint(settings.accent.color)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            MiniPlayerView(onOpen: { showPlayer = true })
        }
        .fullScreenCover(isPresented: $showPlayer) {
            PlayerView()
        }
        .onAppear {
            player.radio = radio
            radio.local = player
            player.visualizerOn = settings.visualizerEnabled
        }
        .onChange(of: settings.visualizerEnabled) { value in
            player.visualizerOn = value
        }
        .preferredColorScheme(.dark)
    }
}
