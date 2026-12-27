import AVFoundation
import Combine
import Foundation
import UIKit

enum SolitaireSound: String {
    case deal, draw, move, flip, foundation, button, victory
}

@MainActor
final class AudioManager: ObservableObject {
    private var musicPlayer: AVAudioPlayer?
    private var effectPlayers: [SolitaireSound: AVAudioPlayer] = [:]
    private var musicEnabled = true
    private var soundsEnabled = true
    private var musicVolume: Float = 0.28
    private var soundVolume: Float = 0.65
    private var interrupted = false

    init() {
        configureSession()
        observeAudioChanges()
    }

    func apply(musicEnabled: Bool, musicVolume: Double, soundsEnabled: Bool, soundVolume: Double) {
        self.musicEnabled = musicEnabled
        self.musicVolume = Float(musicVolume)
        self.soundsEnabled = soundsEnabled
        self.soundVolume = Float(soundVolume)
        musicPlayer?.volume = self.musicVolume
        if musicEnabled { resumeMusic() } else { pauseMusic() }
    }

    func playMusic() {
        guard musicEnabled else { return }
        if musicPlayer == nil, let url = Bundle.main.url(forResource: "music", withExtension: "wav") {
            musicPlayer = try? AVAudioPlayer(contentsOf: url)
            musicPlayer?.numberOfLoops = -1
            musicPlayer?.volume = musicVolume
            musicPlayer?.prepareToPlay()
        }
        musicPlayer?.volume = musicVolume
        if musicPlayer?.isPlaying != true { musicPlayer?.play() }
    }

    func pauseMusic() { musicPlayer?.pause() }

    func resumeMusic() {
        guard musicEnabled, !interrupted else { return }
        playMusic()
    }

    func play(_ sound: SolitaireSound) {
        guard soundsEnabled,
              let url = Bundle.main.url(forResource: sound.rawValue, withExtension: "wav") else { return }
        let player: AVAudioPlayer
        if let cached = effectPlayers[sound] {
            player = cached
            player.currentTime = 0
        } else {
            guard let newPlayer = try? AVAudioPlayer(contentsOf: url) else { return }
            player = newPlayer
            effectPlayers[sound] = newPlayer
        }
        player.volume = soundVolume
        player.prepareToPlay()
        player.play()
    }

    private func configureSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
    }

    private func observeAudioChanges() {
        let center = NotificationCenter.default
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            MainActor.assumeIsolated {
                guard let self, let raw, let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
                if type == .began {
                    self.interrupted = true
                    self.pauseMusic()
                } else {
                    self.interrupted = false
                    self.resumeMusic()
                }
            }
        }
        center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.pauseMusic() }
        }
        center.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.resumeMusic() }
        }
        center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.resumeMusic() }
        }
    }
}
