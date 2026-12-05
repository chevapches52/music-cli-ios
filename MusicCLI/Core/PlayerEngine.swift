import Foundation
import AVFoundation
import MediaPlayer
import Combine

enum AudioSessionManager {
    static func activate() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [])
        try? session.setActive(true)
    }
}

@MainActor
final class PlayerEngine: ObservableObject {
    enum RepeatMode: String, CaseIterable {
        case off
        case all
        case one

        var icon: String {
            switch self {
            case .off, .all: return "repeat"
            case .one: return "repeat.1"
            }
        }
    }

    @Published private(set) var current: Track?
    @Published private(set) var queue: [Track] = []
    @Published private(set) var queueIndex = 0
    @Published private(set) var isPlaying = false
    @Published private(set) var position: Double = 0
    @Published private(set) var duration: Double = 0
    @Published private(set) var spectrum: [Float] = Array(repeating: 0, count: 44)

    @Published var shuffle = false
    @Published var repeatMode: RepeatMode = .off
    @Published var visualizerOn = true
    @Published var errorMessage: String?

    weak var radio: RadioPlayer?

    private lazy var engine = AVAudioEngine()
    private var engineAttached = false
    private let playerNode = AVAudioPlayerNode()
    private let analyzer = SpectrumAnalyzer()

    private var audioFile: AVAudioFile?
    private var sampleRate: Double = 44100
    private var segmentStartFrame: AVAudioFramePosition = 0
    private var segmentStartDate: Date?
    private var pausedFrame: AVAudioFramePosition = 0
    private var token = UUID()
    private var timer: Timer?
    private var tapInstalled = false

    private var interruptionObserver: NSObjectProtocol?
    private var routeObserver: NSObjectProtocol?
    private var shouldResumeAfterInterruption = false

    init() {
        setupRemoteCommands()
        setupObservers()
    }

    // MARK: - Public controls

    func play(_ track: Track, in list: [Track]) {
        queue = list
        queueIndex = list.firstIndex(where: { $0.id == track.id }) ?? 0
        loadAndPlay(track)
    }

    func play(_ track: Track) {
        if let index = queue.firstIndex(where: { $0.id == track.id }) {
            queueIndex = index
        } else {
            queue = [track]
            queueIndex = 0
        }
        loadAndPlay(track)
    }

    func togglePlayPause() {
        if isPlaying {
            pause()
        } else {
            resume()
        }
    }

    func pause() {
        guard isPlaying else { return }
        pausedFrame = currentFrame()
        playerNode.pause()
        isPlaying = false
        segmentStartDate = nil
        position = Double(pausedFrame) / sampleRate
        updateNowPlaying()
    }

    func resume() {
        guard audioFile != nil else { return }
        if duration > 0, position >= duration - 0.2 {
            seek(to: 0)
        }
        AudioSessionManager.activate()
        if !engine.isRunning {
            try? engine.start()
            installTapIfNeeded()
        }
        playerNode.play()
        isPlaying = true
        let offset = Double(pausedFrame - segmentStartFrame) / sampleRate
        segmentStartDate = Date().addingTimeInterval(-offset)
        updateNowPlaying()
    }

    func stopAndClear() {
        token = UUID()
        playerNode.stop()
        isPlaying = false
        segmentStartDate = nil
        current = nil
        queue = []
        queueIndex = 0
        position = 0
        duration = 0
        audioFile = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    func seek(to time: Double) {
        guard audioFile != nil, duration > 0 else { return }
        let clamped = max(0, min(time, max(0, duration - 0.05)))
        let frame = AVAudioFramePosition(clamped * sampleRate)
        let wasPlaying = isPlaying
        pausedFrame = frame
        position = clamped
        start(fromFrame: frame, autoplay: wasPlaying)
        updateNowPlaying()
    }

    func next() {
        guard !queue.isEmpty else { return }
        if shuffle {
            var index = Int.random(in: 0..<queue.count)
            if queue.count > 1 {
                while index == queueIndex { index = Int.random(in: 0..<queue.count) }
            }
            queueIndex = index
        } else if queueIndex + 1 < queue.count {
            queueIndex += 1
        } else if repeatMode == .all {
            queueIndex = 0
        } else {
            playerNode.stop()
            isPlaying = false
            segmentStartDate = nil
            position = duration
            updateNowPlaying()
            return
        }
        loadAndPlay(queue[queueIndex])
    }

    func previous() {
        guard !queue.isEmpty else { return }
        if position > 3 {
            seek(to: 0)
            return
        }
        if queueIndex > 0 {
            queueIndex -= 1
        } else if repeatMode == .all {
            queueIndex = max(0, queue.count - 1)
        } else {
            seek(to: 0)
            return
        }
        loadAndPlay(queue[queueIndex])
    }

    // MARK: - Loading

    private func loadAndPlay(_ track: Track) {
        do {
            let file = try AVAudioFile(forReading: track.url)
            audioFile = file
            sampleRate = file.processingFormat.sampleRate
            duration = Double(file.length) / sampleRate
            position = 0
            pausedFrame = 0
            current = track
            errorMessage = nil
            if radio?.isPlaying == true {
                radio?.stop()
            }
            try prepareEngine(for: file)
            start(fromFrame: 0, autoplay: true)
            updateNowPlaying()
            startTimer()
        } catch {
            isPlaying = false
            errorMessage = "ÐÐµ ÑƒÐ´Ð°Ð»Ð¾ÑÑŒ Ð¾Ñ‚ÐºÑ€Ñ‹Ñ‚ÑŒ Â«\(track.title)Â»: \(error.localizedDescription)"
        }
    }

    private func prepareEngine(for file: AVAudioFile) throws {
        AudioSessionManager.activate()
        if !engineAttached {
            engine.attach(playerNode)
            engineAttached = true
        }
        if tapInstalled {
            engine.mainMixerNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        if engine.isRunning {
            engine.stop()
        }
        engine.disconnectNodeOutput(playerNode)
        engine.connect(playerNode, to: engine.mainMixerNode, format: file.processingFormat)
        engine.prepare()
        try engine.start()
        installTapIfNeeded()
    }

    private func start(fromFrame frame: AVAudioFramePosition, autoplay: Bool) {
        guard let file = audioFile else { return }
        playerNode.stop()
        token = UUID()
        let activeToken = token
        let remaining = AVAudioFramePosition(file.length) - frame
        guard remaining > 0 else { return }

        segmentStartFrame = frame
        pausedFrame = frame
        segmentStartDate = autoplay ? Date() : nil

        playerNode.scheduleSegment(
            file,
            startingFrame: frame,
            frameCount: AVAudioFrameCount(remaining),
            at: nil
        ) { [weak self] in
            DispatchQueue.main.async {
                guard let self, self.token == activeToken else { return }
                self.handleTrackEnd()
            }
        }

        if autoplay {
            playerNode.play()
            isPlaying = true
        } else {
            isPlaying = false
        }
    }

    private func handleTrackEnd() {
        position = duration
        if repeatMode == .one {
            start(fromFrame: 0, autoplay: true)
            updateNowPlaying()
            return
        }

        if shuffle, queue.count > 1 {
            next()
            return
        }
        if queueIndex + 1 < queue.count {
            queueIndex += 1
            loadAndPlay(queue[queueIndex])
        } else if repeatMode == .all, !queue.isEmpty {
            queueIndex = 0
            loadAndPlay(queue[0])
        } else {
            isPlaying = false
            segmentStartDate = nil
            updateNowPlaying()
        }
    }

    private func currentFrame() -> AVAudioFramePosition {
        guard let start = segmentStartDate else { return pausedFrame }
        let elapsed = Date().timeIntervalSince(start)
        let frame = segmentStartFrame + AVAudioFramePosition(elapsed * sampleRate)
        let last = AVAudioFramePosition(duration * sampleRate)
        return min(max(segmentStartFrame, frame), max(segmentStartFrame, last))
    }

    // MARK: - Timer

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isPlaying else { return }
                self.position = Double(self.currentFrame()) / self.sampleRate
            }
        }
    }

    // MARK: - Spectrum

    private func installTapIfNeeded() {
        guard !tapInstalled else { return }
        let mixer = engine.mainMixerNode
        let analyzer = self.analyzer
        mixer.installTap(onBus: 0, bufferSize: 2048, format: nil) { [weak self] buffer, _ in
            analyzer.process(buffer: buffer) { bands in
                DispatchQueue.main.async {
                    self?.spectrum = bands
                }
            }
        }
        tapInstalled = true
    }

    // MARK: - Now Playing

    private func updateNowPlaying() {
        guard let track = current else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.displayArtist,
            MPMediaItemPropertyAlbumTitle: track.displayAlbum,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: position,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
        if let image = ArtworkCache.shared.image(named: track.artworkFile) {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    // MARK: - Remote commands

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.isEnabled = true
        center.pauseCommand.isEnabled = true
        center.togglePlayPauseCommand.isEnabled = true
        center.nextTrackCommand.isEnabled = true
        center.previousTrackCommand.isEnabled = true
        center.changePlaybackPositionCommand.isEnabled = true

        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                if self?.radio?.station != nil {
                    self?.radio?.resume()
                } else {
                    self?.resume()
                }
            }
            return .success
        }

        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                if self?.radio?.station != nil {
                    self?.radio?.pause()
                } else {
                    self?.pause()
                }
            }
            return .success
        }

        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                if self?.radio?.station != nil {
                    self?.radio?.toggle()
                } else {
                    self?.togglePlayPause()
                }
            }
            return .success
        }

        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self, self.radio?.station == nil else { return }
                self.next()
            }
            return .success
        }

        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self, self.radio?.station == nil else { return }
                self.previous()
            }
            return .success
        }

        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            Task { @MainActor in
                guard let self, self.radio?.station == nil else { return }
                self.seek(to: event.positionTime)
            }
            return .success
        }
    }

    // MARK: - Observers

    private func setupObservers() {
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
            Task { @MainActor in
                switch type {
                case .began:
                    self?.shouldResumeAfterInterruption = self?.isPlaying ?? false
                    self?.pause()
                case .ended:
                    let optionsRaw = notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
                    let options = AVAudioSession.InterruptionOptions(rawValue: optionsRaw)
                    if options.contains(.shouldResume), self?.shouldResumeAfterInterruption == true {
                        self?.resume()
                    }
                @unknown default:
                    break
                }
            }
        }

        routeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let raw = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                  let reason = AVAudioSession.RouteChangeReason(rawValue: raw),
                  reason == .oldDeviceUnavailable else { return }
            Task { @MainActor in
                self?.pause()
            }
        }
    }
}
