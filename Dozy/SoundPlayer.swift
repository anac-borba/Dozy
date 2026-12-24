import AVFoundation

@MainActor
final class SoundPlayer {
    enum Effect: String, CaseIterable {
        case crinkle
        case pop
        case land
    }

    static let shared = SoundPlayer()

    var isEnabled = true
    private var players: [Effect: AVAudioPlayer] = [:]

    private init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        for effect in Effect.allCases {
            guard let url = Bundle.main.url(forResource: effect.rawValue, withExtension: "wav") else { continue }
            players[effect] = try? AVAudioPlayer(contentsOf: url)
            players[effect]?.prepareToPlay()
        }
    }

    func play(_ effect: Effect) {
        guard isEnabled, let player = players[effect] else { return }
        player.volume = 1
        player.currentTime = 0
        player.play()
    }

    func fadeOut(_ effect: Effect) {
        players[effect]?.setVolume(0, fadeDuration: 0.08)
    }
}
