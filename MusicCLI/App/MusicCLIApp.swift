import SwiftUI

@main
@MainActor
struct MusicCLIApp: App {
    @StateObject private var settings: AppSettings
    @StateObject private var library: LibraryStore
    @StateObject private var player: PlayerEngine
    @StateObject private var radio: RadioPlayer

    init() {
        AppPaths.prepare()
        _settings = StateObject(wrappedValue: AppSettings())
        _library = StateObject(wrappedValue: LibraryStore())
        _player = StateObject(wrappedValue: PlayerEngine())
        _radio = StateObject(wrappedValue: RadioPlayer())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(settings)
                .environmentObject(library)
                .environmentObject(player)
                .environmentObject(radio)
                .onOpenURL { url in
                    library.handleIncoming(url: url)
                }
        }
    }
}
