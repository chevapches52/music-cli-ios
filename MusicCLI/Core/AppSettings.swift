import Foundation
import Combine

@MainActor
final class AppSettings: ObservableObject {
    private enum Keys {
        static let accent = "settings.accent"
        static let onlineLyrics = "settings.onlineLyrics"
        static let visualizer = "settings.visualizer"
        static let cobaltServer = "settings.cobaltServer"
    }

    private let defaults = UserDefaults.standard

    @Published var accent: AccentColorOption {
        didSet { defaults.set(accent.rawValue, forKey: Keys.accent) }
    }

    @Published var onlineLyrics: Bool {
        didSet { defaults.set(onlineLyrics, forKey: Keys.onlineLyrics) }
    }

    @Published var visualizerEnabled: Bool {
        didSet { defaults.set(visualizerEnabled, forKey: Keys.visualizer) }
    }

    @Published var cobaltServer: String {
        didSet { defaults.set(cobaltServer, forKey: Keys.cobaltServer) }
    }

    init() {
        let d = UserDefaults.standard
        accent = AccentColorOption(rawValue: d.string(forKey: Keys.accent) ?? "") ?? .violet
        onlineLyrics = d.object(forKey: Keys.onlineLyrics) as? Bool ?? true
        visualizerEnabled = d.object(forKey: Keys.visualizer) as? Bool ?? true
        cobaltServer = d.string(forKey: Keys.cobaltServer) ?? "https://cobalt-api.kwiatekmiki.com"
    }
}
