import Foundation
import AVFoundation
import MediaPlayer
import Combine

@MainActor
final class RadioPlayer: ObservableObject {
    @Published private(set) var station: RadioStation?
    @Published private(set) var isPlaying = false
    @Published var nowPlaying: String?
    @Published var errorMessage: String?

    weak var local: PlayerEngine?

    private let player = AVPlayer()
    private var icy: ICYMetadataReader?
    private var itemObservation: NSKeyValueObservation?

    func play(_ station: RadioStation) {
        local?.pause()
        AudioSessionManager.activate()

        self.station = station
        nowPlaying = nil
        errorMessage = nil
        icy?.stop()
        icy = nil

        let item = AVPlayerItem(url: station.url)
        itemObservation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            Task { @MainActor in
                if item.status == .failed {
                    self?.errorMessage = item.error?.localizedDescription ?? "Поток недоступен"
                    self?.isPlaying = false
                }
            }
        }

        player.replaceCurrentItem(with: item)
        player.play()
        isPlaying = true
        updateNowPlaying()

        if !station.isHiRes {
            let reader = ICYMetadataReader { [weak self] title in
                Task { @MainActor in
                    self?.nowPlaying = title
                    self?.updateNowPlaying()
                }
            }
            reader.start(url: station.url)
            icy = reader
        }
    }

    func pause() {
        guard isPlaying else { return }
        player.pause()
        isPlaying = false
        updateNowPlaying()
    }

    func resume() {
        guard station != nil else { return }
        AudioSessionManager.activate()
        player.play()
        isPlaying = true
        updateNowPlaying()
    }

    func toggle() {
        if isPlaying {
            pause()
        } else {
            resume()
        }
    }

    func stop() {
        player.pause()
        player.replaceCurrentItem(with: nil)
        isPlaying = false
        station = nil
        nowPlaying = nil
        itemObservation = nil
        icy?.stop()
        icy = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    private func updateNowPlaying() {
        guard let station else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        let info: [String: Any] = [
            MPMediaItemPropertyTitle: station.name,
            MPMediaItemPropertyArtist: nowPlaying ?? station.detail,
            MPNowPlayingInfoPropertyIsLiveStream: true,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
