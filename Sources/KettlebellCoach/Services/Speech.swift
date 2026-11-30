import AVFoundation

/// Spoken cues during a snack. Uses the voice picked in the dashboard, else the best installed English voice
/// (Premium, then Enhanced, then the default ones).
final class Speech {
    static let shared = Speech()
    private let synth = AVSpeechSynthesizer()
    /// Debug flag (--mute) only; the dashboard setting lives in Program.settings.voiceEnabled.
    var enabled = true

    /// English voices, best quality first.
    static var englishVoices: [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix("en") && !$0.voiceTraits.contains(.isNoveltyVoice) }
            .sorted { ($0.quality.rawValue, $0.language == "en-US" ? 1 : 0) > ($1.quality.rawValue, $1.language == "en-US" ? 1 : 0) }
    }

    static var hasNaturalVoice: Bool { englishVoices.first.map { $0.quality != .default } ?? false }

    static func label(_ v: AVSpeechSynthesisVoice) -> String {
        let q = v.quality == .premium ? "Premium" : v.quality == .enhanced ? "Enhanced" : "Basic"
        return "\(v.name) (\(q), \(v.language))"
    }

    var voice: AVSpeechSynthesisVoice? {
        Program.settings.voiceID.flatMap(AVSpeechSynthesisVoice.init(identifier:)) ?? Self.englishVoices.first
    }

    func say(_ text: String, force: Bool = false) {
        guard force || (enabled && Program.settings.voiceEnabled) else { return }
        if synth.isSpeaking { synth.stopSpeaking(at: .word) }
        let u = AVSpeechUtterance(string: text)
        u.voice = voice
        synth.speak(u)
    }

    func stop() {
        synth.stopSpeaking(at: .immediate)
    }
}
