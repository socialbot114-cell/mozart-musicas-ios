import AVFoundation
import Combine
import MediaPlayer

@MainActor
final class PlaybackService: NSObject, ObservableObject {
    @Published private(set) var isPlaying = false
    @Published private(set) var currentTrack: Track?
    @Published private(set) var currentTime: Double = 0
    @Published private(set) var duration: Double = 0
    @Published private(set) var isRepeating = false
    @Published private(set) var isMuted = false

    /// Pedidos vindos da tela de bloqueio e da Central de Controle. O AppModel decide a faixa seguinte.
    var onNextTrackRequested: (() -> Void)?
    var onPreviousTrackRequested: (() -> Void)?

    private let player = AVPlayer()
    private var timeObserver: Any?
    private var itemEndObserver: NSObjectProtocol?
    private var resumeAfterInterruption = false

    override init() {
        super.init()
        configureAudioSession()
        configureRemoteCommands()
        observeAudioSession()
        installTimeObserver()
    }

    deinit {
        if let timeObserver {
            player.removeTimeObserver(timeObserver)
        }
        if let itemEndObserver {
            NotificationCenter.default.removeObserver(itemEndObserver)
        }
    }

    func play(_ track: Track) {
        guard track.rightsStatus == "approved" else { return }
        currentTrack = track
        currentTime = 0
        duration = track.durationSeconds ?? 0
        resumeAfterInterruption = false

        guard let url = Self.url(for: track) else {
            player.replaceCurrentItem(with: nil)
            isPlaying = false
            updateNowPlaying(for: track)
            return
        }

        let item = AVPlayerItem(url: url)
        if let itemEndObserver {
            NotificationCenter.default.removeObserver(itemEndObserver)
        }
        itemEndObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.handleItemDidEnd() }
        }
        player.replaceCurrentItem(with: item)
        player.play()
        isPlaying = true
        updateNowPlaying(for: track)
    }

    func toggle() {
        if isPlaying {
            pause()
        } else if currentTrack != nil {
            resume()
        }
    }

    func resume() {
        guard currentTrack != nil else { return }
        // Depois do fim da faixa, o play recomeça do início em vez de parar no final.
        if duration > 0, currentTime >= duration - 0.5 {
            player.seek(to: .zero)
            currentTime = 0
        }
        player.play()
        isPlaying = true
        updateNowPlayingPlayback()
    }

    func pause() {
        player.pause()
        isPlaying = false
        updateNowPlayingPlayback()
    }

    func seek(to seconds: Double) {
        let upper = duration > 0 ? duration : seconds
        let clamped = max(0, min(seconds, upper))
        player.seek(to: CMTime(seconds: clamped, preferredTimescale: 600))
        currentTime = clamped
        updateNowPlayingPlayback()
    }

    func toggleRepeat() {
        isRepeating.toggle()
    }

    func toggleMute() {
        isMuted.toggle()
        player.isMuted = isMuted
    }

    private func handleItemDidEnd() {
        if isRepeating {
            player.seek(to: .zero)
            player.play()
            currentTime = 0
            isPlaying = true
        } else {
            isPlaying = false
            currentTime = duration
        }
        updateNowPlayingPlayback()
    }

    private static func url(for track: Track) -> URL? {
        guard let value = track.audioPath, let path = BundleResourcePath(value) else { return nil }
        return path.url(in: .main)
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [])
        try? session.setActive(true)
    }

    private func installTimeObserver() {
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            guard let self else { return }
            self.currentTime = time.seconds
            if let itemDuration = self.player.currentItem?.duration.seconds,
               itemDuration.isFinite, itemDuration > 0 {
                self.duration = itemDuration
            }
            self.updateNowPlayingPlayback()
        }
    }

    private func observeAudioSession() {
        let center = NotificationCenter.default
        center.addObserver(
            self,
            selector: #selector(audioSessionInterrupted(_:)),
            name: AVAudioSession.interruptionNotification,
            object: nil
        )
        center.addObserver(
            self,
            selector: #selector(audioRouteChanged(_:)),
            name: AVAudioSession.routeChangeNotification,
            object: nil
        )
    }

    @objc private func audioSessionInterrupted(_ notification: Notification) {
        let typeValue = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
        let optionsValue = notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
        Task { @MainActor [weak self] in
            self?.applyInterruption(typeValue: typeValue, optionsValue: optionsValue)
        }
    }

    private func applyInterruption(typeValue: UInt?, optionsValue: UInt) {
        guard let typeValue, let type = AVAudioSession.InterruptionType(rawValue: typeValue) else { return }
        switch type {
        case .began:
            resumeAfterInterruption = isPlaying
            pause()
        case .ended:
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
            if resumeAfterInterruption, options.contains(.shouldResume) {
                resume()
            }
            resumeAfterInterruption = false
        @unknown default:
            break
        }
    }

    @objc private func audioRouteChanged(_ notification: Notification) {
        let reasonValue = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
        Task { @MainActor [weak self] in
            // Fone desconectado: pausa, como os demais apps de música do iOS.
            guard let reasonValue,
                  AVAudioSession.RouteChangeReason(rawValue: reasonValue) == .oldDeviceUnavailable else { return }
            self?.pause()
        }
    }

    private func updateNowPlaying(for track: Track) {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.work,
            MPMediaItemPropertyArtist: track.composer,
        ]
        if duration > 0 {
            info[MPMediaItemPropertyPlaybackDuration] = duration
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        updateNowPlayingPlayback()
    }

    /// Mantém tempo decorrido, taxa e estado na tela de bloqueio em sincronia com o player.
    private func updateNowPlayingPlayback() {
        guard currentTrack != nil else { return }
        let center = MPNowPlayingInfoCenter.default()
        var info = center.nowPlayingInfo ?? [:]
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        if duration > 0 {
            info[MPMediaItemPropertyPlaybackDuration] = duration
        }
        center.nowPlayingInfo = info
        center.playbackState = isPlaying ? .playing : .paused
    }

    private func configureRemoteCommands() {
        let commands = MPRemoteCommandCenter.shared()
        commands.playCommand.isEnabled = true
        commands.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.resume() }
            return .success
        }
        commands.pauseCommand.isEnabled = true
        commands.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        commands.togglePlayPauseCommand.isEnabled = true
        commands.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.toggle() }
            return .success
        }
        commands.nextTrackCommand.isEnabled = true
        commands.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.onNextTrackRequested?() }
            return .success
        }
        commands.previousTrackCommand.isEnabled = true
        commands.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.onPreviousTrackRequested?() }
            return .success
        }
    }
}
