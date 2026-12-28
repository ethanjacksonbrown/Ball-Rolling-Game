import AVFoundation
import Foundation

/// Loops the in-game theme ("5 Bells (NES)" by congusbongus).
final class GameMusic {
    static let shared = GameMusic()

    private var player: AVAudioPlayer?
    private var wantsPlaying = false
    private var didConfigureSession = false

    private init() {
        prepare()
    }

    func prepare() {
        configureSessionIfNeeded()
        guard player == nil else { return }
        guard let url = Bundle.main.url(forResource: "biome_theme", withExtension: "m4a") else {
            assertionFailure("Missing biome_theme.m4a in app bundle")
            return
        }
        do {
            let audio = try AVAudioPlayer(contentsOf: url)
            audio.numberOfLoops = -1 // seamless native loop — no end gap
            audio.prepareToPlay()
            player = audio
            applyVolume()
        } catch {
            assertionFailure("Failed to load theme audio: \(error)")
        }
    }

    /// Start looping (menu on launch, return from mute, etc.).
    func start() {
        wantsPlaying = true
        ensurePlaying()
    }

    func stop() {
        wantsPlaying = false
        player?.stop()
    }

    /// Kept for call-site compatibility; tempo stays at the track's native rate.
    func setRacing(_ racing: Bool) {
        _ = racing
    }

    /// Re-check music volume after Settings changes.
    func refreshFromSettings() {
        applyVolume()
        if SoundSettings.musicVolume <= 0.001 {
            player?.pause()
        } else if wantsPlaying {
            ensurePlaying()
        }
    }

    private func applyVolume() {
        player?.volume = max(0, min(1, SoundSettings.musicVolume))
    }

    private func ensurePlaying() {
        prepare()
        guard wantsPlaying else { return }
        guard SoundSettings.musicVolume > 0.001 else { return }
        guard let player else { return }
        applyVolume()
        if !player.isPlaying {
            player.play()
        }
    }

    private func configureSessionIfNeeded() {
        guard !didConfigureSession else { return }
        didConfigureSession = true
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true, options: [])
        } catch {
            // Non-fatal — theme simply won't play if audio session fails.
        }
    }
}
